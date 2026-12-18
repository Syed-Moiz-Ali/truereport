package com.truereport.shared.i18n;

import com.truereport.shared.i18n.ContentTranslationStore.TranslationRow;
import com.truereport.shared.i18n.TranslationJobStore.JobRow;
import com.truereport.shared.leases.WorkerLeaseService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionStatus;

import javax.sql.DataSource;
import java.sql.Connection;
import java.sql.DatabaseMetaData;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;

/**
 * FULLTEST F2 (shared/i18n): ContentTranslationWorker branches the
 * integration suite never reaches — provider absence, scheduler failure
 * containment, 429 pause-and-requeue, placeholder loss, retry exhaustion,
 * null provider result, and the whole TO_CANONICAL derive-and-fan-out
 * path (unchanged echo, refused canonical update, already-current skip).
 * Collaborators are Mockito doubles around a mock transaction manager.
 */
class ContentTranslationWorkerBranchesTest {

    private ContentTranslationStore translations;
    private TranslationJobStore jobs;
    private ContentSourceCatalog sources;
    private ContentChangePublisher changes;
    private LanguageCatalog languages;
    private ContentTranslationService service;
    private ContentProtector protector;
    private TranslationGlossaryStore glossary;
    private ObjectProvider<TranslationProvider> providerSource;
    private TranslationProvider provider;
    private PlatformTransactionManager txManager;
    private DataSource dataSource;
    private WorkerLeaseService leases;
    private ContentTranslationWorker worker;

    @BeforeEach
    @SuppressWarnings("unchecked")
    void setUp() throws Exception {
        translations = Mockito.mock(ContentTranslationStore.class);
        jobs = Mockito.mock(TranslationJobStore.class);
        sources = Mockito.mock(ContentSourceCatalog.class);
        changes = Mockito.mock(ContentChangePublisher.class);
        languages = Mockito.mock(LanguageCatalog.class);
        service = Mockito.mock(ContentTranslationService.class);
        protector = Mockito.mock(ContentProtector.class);
        glossary = Mockito.mock(TranslationGlossaryStore.class);
        providerSource = Mockito.mock(ObjectProvider.class);
        provider = Mockito.mock(TranslationProvider.class);
        txManager = Mockito.mock(PlatformTransactionManager.class);
        Mockito.when(txManager.getTransaction(any())).thenReturn(Mockito.mock(TransactionStatus.class));
        dataSource = mysqlDataSource();
        leases = Mockito.mock(WorkerLeaseService.class);

        Mockito.when(languages.defaultLanguage()).thenReturn("en");
        Mockito.when(languages.languages()).thenReturn(List.of("en", "es"));
        Mockito.when(service.hash(anyString())).thenAnswer(invocation -> "hash:" + invocation.getArgument(0));
        Mockito.when(glossary.find(anyString(), anyString())).thenReturn(List.of());
        Mockito.when(glossary.applyPostEdit(anyString(), any())).thenAnswer(invocation -> invocation.getArgument(0));
        Mockito.when(protector.protect(anyString(), any(), any()))
                .thenAnswer(invocation -> new ContentProtector.Protection(invocation.getArgument(0), Map.of()));
        Mockito.when(protector.restore(anyString(), any()))
                .thenAnswer(invocation -> invocation.getArgument(0));
        Mockito.when(translations.field(anyString(), anyString())).thenReturn(Optional.empty());
        Mockito.when(provider.id()).thenReturn("fake");
        Mockito.when(providerSource.getIfAvailable()).thenReturn(provider);
        Mockito.when(sources.lenientMachineGuards(anyString())).thenReturn(false);

        worker = new ContentTranslationWorker(translations, jobs, sources, changes, languages,
                service, protector, glossary, providerSource, txManager, dataSource, leases,
                true, 25, 3, 30, 300);
    }

    private static DataSource mysqlDataSource() throws Exception {
        DataSource ds = Mockito.mock(DataSource.class);
        Connection connection = Mockito.mock(Connection.class);
        DatabaseMetaData metaData = Mockito.mock(DatabaseMetaData.class);
        Mockito.when(ds.getConnection()).thenReturn(connection);
        Mockito.when(connection.getMetaData()).thenReturn(metaData);
        Mockito.when(metaData.getDatabaseProductName()).thenReturn("MySQL");
        return ds;
    }

    private static JobRow fromCanonicalJob(int attempts) {
        return new JobRow("job-1", "ITEM", "item-1", "label", "es",
                TranslationJobStore.FROM_CANONICAL, "PENDING", attempts, null, null, null);
    }

    private static JobRow toCanonicalJob() {
        return new JobRow("job-1", "ITEM", "item-1", "label", "es",
                TranslationJobStore.TO_CANONICAL, "PENDING", 0, null, null, null);
    }

    private static TranslationRow row(String lang, String body, String status) {
        return new TranslationRow("item-1", "label", lang, body, "AUTHORED", status, lang, "hash:x", null);
    }

    private void stubFromCanonicalSource(String source) {
        Mockito.when(sources.source(eq("ITEM"), eq("item-1"), eq("label"), eq("en"))).thenReturn(source);
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("es")))
                .thenReturn(Optional.empty());
    }

    @Test
    void providerUnavailableReturnsZeroWithoutClaiming() {
        Mockito.when(providerSource.getIfAvailable()).thenReturn(null);
        assertEquals(0, worker.workOnce());
        Mockito.verify(jobs, Mockito.never()).due(anyInt(), anyBoolean());
    }

    @Test
    void scheduledContainsRuntimeFailures() {
        Mockito.when(providerSource.getIfAvailable()).thenThrow(new RuntimeException("boom"));
        Mockito.when(leases.tryAcquire(Mockito.anyString())).thenReturn(true);
        worker.scheduled(); // must swallow and log, never propagate
        Mockito.verify(leases).release(ContentTranslationWorker.WORKER_LEASE);
    }

    @Test
    void rateLimitedBatchPausesWorkerAndRequeuesWithoutSpendingAttempt() {
        stubFromCanonicalSource("Brake pad worn");
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(fromCanonicalJob(0)));
        Mockito.when(provider.translate(any(), eq("en"), eq("es")))
                .thenThrow(new TranslationProviderException("429", true, 120, null));

        assertEquals(1, worker.workOnce());

        ArgumentCaptor<LocalDateTime> resumeAt = ArgumentCaptor.forClass(LocalDateTime.class);
        Mockito.verify(jobs).requeueRateLimited(eq("job-1"), resumeAt.capture());
        LocalDateTime now = LocalDateTime.now();
        assertTrue(resumeAt.getValue().isAfter(now.plusSeconds(100)), "resume ~120s out");
        assertTrue(resumeAt.getValue().isBefore(now.plusSeconds(140)), "resume ~120s out");
        Mockito.verify(jobs, Mockito.never()).markPending(anyString(), any());
        Mockito.verify(jobs, Mockito.never()).markFailed(anyString(), anyString());

        // Paused: the next pass must not claim more work.
        assertEquals(0, worker.workOnce());
        Mockito.verify(jobs, Mockito.times(1)).due(anyInt(), anyBoolean());
    }

    @Test
    void retryExhaustionMarksJobFailed() {
        stubFromCanonicalSource("Brake pad worn");
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(fromCanonicalJob(2)));
        Mockito.when(provider.translate(any(), eq("en"), eq("es")))
                .thenThrow(new TranslationProviderException("provider down", true));

        assertEquals(1, worker.workOnce());
        Mockito.verify(jobs).markFailed("job-1", "provider down");
        Mockito.verify(jobs, Mockito.never()).markPending(anyString(), any());
    }

    @Test
    void nullProviderResultIsRetriedAsSizeMismatch() {
        stubFromCanonicalSource("Brake pad worn");
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(fromCanonicalJob(0)));
        Mockito.when(provider.translate(any(), eq("en"), eq("es"))).thenReturn(null);

        assertEquals(1, worker.workOnce());
        Mockito.verify(jobs).markPending(eq("job-1"), any(LocalDateTime.class));
        Mockito.verify(jobs, Mockito.never()).markFailed(anyString(), anyString());
    }

    @Test
    void placeholderLossMarksJobFailedWithProtectorMessage() {
        stubFromCanonicalSource("Brake pad worn");
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(fromCanonicalJob(0)));
        Mockito.when(provider.translate(any(), eq("en"), eq("es")))
                .thenReturn(Map.of("Brake pad worn", "Frenos gastados"));
        Mockito.when(protector.restore(anyString(), any()))
                .thenThrow(new ContentProtector.PlaceholderLostException("token lost"));

        assertEquals(1, worker.workOnce());
        Mockito.verify(jobs).markFailed("job-1", "token lost");
        Mockito.verify(translations, Mockito.never()).upsert(anyString(), anyString(), anyString(),
                anyString(), anyString(), anyString(), anyString(), anyString(), anyString(), any(), any());
        Mockito.verify(jobs, Mockito.never()).markDone(anyString());
    }

    @Test
    void toCanonicalDerivesEnglishAndFansOut() {
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(toCanonicalJob()));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("es")))
                .thenReturn(Optional.of(row("es", "Freno desgastado", "REVIEWED")));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("en")))
                .thenReturn(Optional.of(row("en", "Old canonical", "PENDING_REVIEW")));
        Mockito.when(sources.source(eq("ITEM"), eq("item-1"), eq("label"), eq("en")))
                .thenReturn("Something else entirely");
        Mockito.when(sources.updateSource(eq("ITEM"), eq("item-1"), eq("label"), eq("Brake pad worn")))
                .thenReturn(true);
        Mockito.when(provider.translate(any(), eq("es"), eq("en")))
                .thenReturn(Map.of("Freno desgastado", "Brake pad worn"));

        assertEquals(1, worker.workOnce());

        Mockito.verify(translations).upsert(eq("ITEM"), eq("item-1"), eq("label"), eq("en"),
                eq("Brake pad worn"), eq("MACHINE"), eq("PENDING_REVIEW"), eq("es"),
                eq("hash:Brake pad worn"), eq("fake"), isNull());
        Mockito.verify(translations).upsert(eq("ITEM"), eq("item-1"), eq("label"), eq("es"),
                eq("Freno desgastado"), eq("AUTHORED"), eq("REVIEWED"), eq("es"),
                eq("hash:Brake pad worn"), isNull(), isNull());
        Mockito.verify(changes).canonicalChanged("ITEM", "item-1", "label", "Brake pad worn", "es");
        Mockito.verify(jobs).markDone("job-1");
    }

    @Test
    void toCanonicalEchoedTextFailsNoChange() {
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(toCanonicalJob()));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("es")))
                .thenReturn(Optional.of(row("es", "Freno desgastado", "REVIEWED")));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("en")))
                .thenReturn(Optional.empty());
        Mockito.when(provider.translate(any(), eq("es"), eq("en")))
                .thenReturn(Map.of("Freno desgastado", "Freno desgastado"));

        assertEquals(1, worker.workOnce());
        Mockito.verify(jobs).markFailed("job-1", "NO_CHANGE");
        Mockito.verify(sources, Mockito.never()).updateSource(anyString(), anyString(), anyString(), anyString());
    }

    @Test
    void toCanonicalRefusedUpdateFailsWithCanonicalMessage() {
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(toCanonicalJob()));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("es")))
                .thenReturn(Optional.of(row("es", "Freno desgastado", "REVIEWED")));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("en")))
                .thenReturn(Optional.of(row("en", "Old canonical", "STALE")));
        Mockito.when(sources.updateSource(anyString(), anyString(), anyString(), anyString()))
                .thenReturn(false);
        Mockito.when(provider.translate(any(), eq("es"), eq("en")))
                .thenReturn(Map.of("Freno desgastado", "Brake pad worn"));

        assertEquals(1, worker.workOnce());
        Mockito.verify(jobs).markFailed(eq("job-1"), Mockito.contains("Cannot update canonical source"));
        Mockito.verify(changes, Mockito.never()).canonicalChanged(anyString(), anyString(), anyString(), anyString(), anyString());
    }

    @Test
    void toCanonicalAlreadyCurrentSkipsProviderEntirely() {
        Mockito.when(jobs.due(anyInt(), anyBoolean())).thenReturn(List.of(toCanonicalJob()));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("es")))
                .thenReturn(Optional.of(row("es", "Freno desgastado", "REVIEWED")));
        Mockito.when(translations.find(eq("ITEM"), eq("item-1"), eq("label"), eq("en")))
                .thenReturn(Optional.of(row("en", "Brake pad worn", "PENDING_REVIEW")));
        Mockito.when(sources.source(eq("ITEM"), eq("item-1"), eq("label"), eq("en")))
                .thenReturn("Brake pad worn");

        assertEquals(1, worker.workOnce());
        Mockito.verify(provider, Mockito.never()).translate(any(), anyString(), anyString());
        Mockito.verify(jobs).markDone("job-1");
    }

    @Test
    void constructorToleratesBrokenDataSourceAsNonMySql() throws Exception {
        DataSource broken = Mockito.mock(DataSource.class);
        Mockito.when(broken.getConnection()).thenThrow(new java.sql.SQLException("no db"));
        ContentTranslationWorker tolerant = new ContentTranslationWorker(translations, jobs, sources,
                changes, languages, service, protector, glossary, providerSource, txManager, broken,
                leases, true, 25, 3, 30, 300);

        Mockito.when(providerSource.getIfAvailable()).thenReturn(null);
        assertEquals(0, tolerant.workOnce());
        Mockito.verify(jobs, Mockito.never()).due(anyInt(), eq(true));
    }

    @Test
    void staticGuards() {
        assertEquals("Fish and Chips", ContentTranslationWorker.normalizeAmpersands("Fish & Chips"));
        assertEquals("", ContentTranslationWorker.normalizeAmpersands(null));
        assertEquals("A and B", ContentTranslationWorker.normalizeAmpersands("A  &  B"));

        assertTrue(ContentTranslationWorker.unchanged("Hello  World", "hello world"));
        assertTrue(ContentTranslationWorker.unchanged(null, "  "));
        assertFalse(ContentTranslationWorker.unchanged("Hello", "Hola"));

        assertTrue(ContentTranslationWorker.truncated("one two three four", "uno", false));
        assertTrue(ContentTranslationWorker.truncated("one two", "  ", false));
        assertFalse(ContentTranslationWorker.truncated("", "  ", false));
        assertTrue(ContentTranslationWorker.truncated("one two", "uno y", false));
        assertFalse(ContentTranslationWorker.truncated("one two three", "uno dos tres", false));
        assertTrue(ContentTranslationWorker.shortLabel("Brake pads"));
        assertFalse(ContentTranslationWorker.shortLabel(""));
        assertFalse(ContentTranslationWorker.shortLabel("one two three four"));
    }
}
