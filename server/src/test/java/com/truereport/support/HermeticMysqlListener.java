package com.truereport.support;

import org.junit.platform.launcher.TestExecutionListener;
import org.junit.platform.launcher.TestPlan;

/**
 * M0-09: starts the hermetic MySQL container (and its seed) before any
 * test execution in this JVM — deterministically ahead of every
 * Spring context, unlike JUnit extensions whose BeforeAll ordering
 * relative to SpringExtension is not guaranteed (probed on this repo;
 * also note JUnit 6 renamed these hooks to testPlanExecution*).
 * Registered via META-INF/services on the test classpath. No-op when
 * Docker is unavailable (local env-datasource fallback).
 */
public class HermeticMysqlListener implements TestExecutionListener {

    @Override
    public void testPlanExecutionStarted(TestPlan testPlan) {
        HermeticMysql.container();
    }

    @Override
    public void testPlanExecutionFinished(TestPlan testPlan) {
        HermeticMysql.stopQuietly();
    }
}
