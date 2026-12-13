package com.truereport;

import org.junit.jupiter.api.Test;
import org.mockito.MockedStatic;
import org.mockito.Mockito;
import org.springframework.boot.SpringApplication;

import static org.mockito.ArgumentMatchers.eq;

/**
 * FULLTEST F2: the application entry point delegates to SpringApplication
 * with this application class and the raw args.
 */
class TrueReportApplicationTest {

    @Test
    void mainDelegatesToSpringApplication() {
        try (MockedStatic<SpringApplication> mocked = Mockito.mockStatic(SpringApplication.class)) {
            String[] args = {"--spring.profiles.active=dev"};
            TrueReportApplication.main(args);
            mocked.verify(() -> SpringApplication.run(eq(TrueReportApplication.class), eq(args)));
        }
    }
}
