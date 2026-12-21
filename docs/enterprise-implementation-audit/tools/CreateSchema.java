import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.Statement;

/**
 * Creates an isolated audit schema on the local MySQL so a test class can be
 * re-run against a clean database. Credentials come from the environment
 * (DB_URL, DB_USER, DB_PASSWORD) - nothing is printed.
 */
public class CreateSchema {
    public static void main(String[] args) throws Exception {
        String schema = args.length > 0 ? args[0] : "truereport_audit_clean";
        if (!schema.matches("[a-z0-9_]+")) throw new IllegalArgumentException("bad schema name");
        String url = System.getenv("DB_URL");
        String user = System.getenv("DB_USER");
        String password = System.getenv("DB_PASSWORD");
        int q = url.indexOf('?');
        String base = q < 0 ? url : url.substring(0, q);
        int lastSlash = base.lastIndexOf('/');
        String serverUrl = base.substring(0, lastSlash) + "/?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC";
        try (Connection c = DriverManager.getConnection(serverUrl, user, password);
             Statement s = c.createStatement()) {
            s.execute("CREATE DATABASE IF NOT EXISTS " + schema
                    + " CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci");
        }
        System.out.println("schema ready: " + schema);
    }
}
