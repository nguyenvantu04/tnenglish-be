import com.example.tnenglish.ai.AiAllowanceService;
import com.example.tnenglish.client.AuthApiClient;
import com.example.tnenglish.dto.response.InternalUserSummaryView;
import com.example.tnenglish.common.ai.AiAllowance;
import com.example.tnenglish.config.PremiumPackageProperties;
import com.example.tnenglish.service.PlanCatalogService;
import com.example.tnenglish.authservice.entity.User;
import com.example.tnenglish.authservice.enums.Plan;
import com.example.tnenglish.authservice.enums.PremiumPackage;
import com.example.tnenglish.authservice.repository.UserRepository;
import com.example.tnenglish.authservice.service.impl.PremiumGrantService;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.web.server.ResponseStatusException;
import java.lang.reflect.Proxy;
import java.time.*;
import java.util.*;

/** Runs only against the disposable SQL container, never learner accounts/providers. */
public class AllowanceRegression {
    static final String USER = "00000000-0000-4000-8000-000000000214";
    static final Map<String,Integer> FREE = Map.of("speaking.practice",1800,"writing.grading",5,
        "reading.explanation",30,"vocabulary.context-reading",5,"vocabulary.word-lookup",20);
    static final Map<String,Integer> PREMIUM = Map.of("speaking.practice",3600,"writing.grading",15,
        "reading.explanation",90,"vocabulary.context-reading",15,"vocabulary.word-lookup",60);
    static int checks;
    static void check(boolean ok, String label) { if(!ok) throw new AssertionError(label); checks++; }
    static class Identity extends AuthApiClient {
        boolean premium, blocked;
        Identity() { super("http://127.0.0.1:1", "mock-no-network"); }
        @Override public InternalUserSummaryView getAllowanceSummary(String id) {
            return new InternalUserSummaryView(id,null,null,null,"USER",15,
                // Deliberately stale stored PREMIUM: effective premiumActive must win.
                "PREMIUM", premium?Instant.now().plusSeconds(864000):Instant.now().minusSeconds(1),premium,blocked);
        }
    }
    @SuppressWarnings("unchecked")
    static List<AiAllowanceService.Usage> rows(AiAllowanceService service) {
        return (List<AiAllowanceService.Usage>) service.self(USER).get("features");
    }
    static void fixture(JdbcTemplate jdbc, String scenario) {
        try {
            String script = java.nio.file.Files.readString(java.nio.file.Path.of("dbchangelog/224_premium_allowance_regression_fixture.sql"))
                .replace(":on error exit", "").replace("$(Scenario)", scenario);
            for (String batch : script.split("(?m)^GO\\s*$")) if (!batch.isBlank()) jdbc.execute(batch);
        } catch (java.io.IOException ex) { throw new RuntimeException(ex); }
    }
    public static void main(String[] args) {
        String url = System.getenv("PREMIUM_TEST_JDBC_URL");
        if(url==null || !url.contains("127.0.0.1:11434;") || !"YES".equals(System.getenv("DISPOSABLE_SQL_ONLY")))
            throw new IllegalStateException("Disposable SQL guard missing");
        var ds = new DriverManagerDataSource(url,"sa",System.getenv("MSSQL_SA_PASSWORD"));
        var jdbc = new JdbcTemplate(ds);
        check("premium-policy-test".equals(jdbc.queryForObject("SELECT CONVERT(nvarchar(128),SERVERPROPERTY('ServerName'))",String.class)),"disposable SQL instance identity");
        var identity = new Identity();
        var service = new AiAllowanceService(jdbc,new DataSourceTransactionManager(ds),identity);
        var catalog = new PlanCatalogService(new PremiumPackageProperties(),service,new ObjectMapper());
        boolean before = args.length>0 && args[0].equals("before");
        if(before) {
            for(var e:FREE.entrySet()) service.baseline(e.getKey().split("\\.")[0],new AiAllowance.Request(e.getKey(),USER,e.getValue()));
            java.nio.file.Path out = java.nio.file.Path.of(".local/premium-catalog-before.txt");
            try { java.nio.file.Files.writeString(out,catalog.catalog().version()); } catch(Exception ex) { throw new RuntimeException(ex); }
            check(catalog.catalog().benefits().stream().allMatch(b->b.limit().equals(FREE.get(b.feature()))),"initial inherited catalog");
            System.out.println("BEFORE: "+checks+" assertions passed");
            return;
        }
        var current = catalog.catalog();
        try { check(!current.version().equals(java.nio.file.Files.readString(java.nio.file.Path.of(".local/premium-catalog-before.txt"))),"catalog version changes for checkout review"); }
        catch(Exception ex) { throw new RuntimeException(ex); }
        check(current.offers().stream().map(PlanCatalogService.Offer::amountVnd).toList().equals(List.of(50000L,120000L,365000L)),"prices unchanged");
        check(current.offers().stream().map(PlanCatalogService.Offer::months).toList().equals(List.of(1L,3L,12L)),"calendar package durations unchanged");
        for(var benefit:current.benefits()) {
            check(benefit.limit().equals((benefit.plan().equals("PREMIUM")?PREMIUM:FREE).get(benefit.feature())),"catalog exact "+benefit.feature()+benefit.plan());
            check(benefit.timezone().equals(AiAllowanceService.ZONES.get(benefit.feature())),"timezone retained");
        }
        // Seed artificial consumption only in isolated SQL, with no real account or provider request.
        fixture(jdbc,"seed");
        for(boolean premium:List.of(false,true,false)) {
            identity.premium=premium;
            for(var e:FREE.entrySet()) {
                String feature=e.getKey();
                var decision=service.decision(feature.split("\\.")[0],new AiAllowance.Request(feature,USER,e.getValue()));
                check(decision.limit()==(premium?PREMIUM:FREE).get(feature),"effective plan enforcement "+feature+premium);
            }
            for(var row:rows(service)) {
                check(row.limit().equals((premium?PREMIUM:FREE).get(row.feature())),"usage limit follows policy");
                if(row.feature().equals("reading.explanation")) {
                    check(row.used()==1L,"upgrade/downgrade retains consumed reading");
                    check(row.remaining()==row.limit()-1L,"remaining recomputed not refilled");
                }
            }
        }
        identity.premium=true;
        fixture(jdbc,"bonus");
        var extra=rows(service).stream().filter(r->r.feature().equals("reading.explanation")).findFirst().orElseThrow();
        check(extra.limit()==93 && extra.remaining()==92 && extra.used()==1,"existing bonus stacks without resetting usage");
        fixture(jdbc,"block");
        check(rows(service).stream().filter(r->r.feature().equals("reading.explanation")).findFirst().orElseThrow().remaining()==0,"blocked remains zero");
        var blocked=service.decision("reading",new AiAllowance.Request("reading.explanation",USER,30));
        check(blocked.blocked(),"enforcement preserves block");
        fixture(jdbc,"cap");
        check(service.decision("reading",new AiAllowance.Request("reading.explanation",USER,30)).limit()==1000000,"cap retained");
        fixture(jdbc,"clear");
        // An exhausted Free user gains only the difference; downgrade does not erase >Free usage.
        fixture(jdbc,"exhaust");
        identity.premium=false;
        var free=rows(service).stream().filter(r->r.feature().equals("reading.explanation")).findFirst().orElseThrow();
        check(free.used()==35 && free.remaining()==0,"expiry retains over-Free usage");
        identity.premium=true;
        var upgraded=rows(service).stream().filter(r->r.feature().equals("reading.explanation")).findFirst().orElseThrow();
        check(upgraded.used()==35 && upgraded.remaining()==55,"upgrade grants difference only");
        identity.blocked=true;
        try { service.decision("reading",new AiAllowance.Request("reading.explanation",USER,30)); throw new AssertionError("deactivated accepted"); }
        catch(ResponseStatusException ex) { check(ex.getStatusCode().value()==403,"deactivated still forbidden"); }
        identity.blocked=false;
        // Real Identity renewal implementation; repository is an in-memory fake, not a live account.
        var user=new User(); user.setId(USER); user.setPlan(Plan.PREMIUM);
        Instant now=Instant.parse("2030-01-31T10:00:00Z"); user.setPremiumStartedAt(now.minusSeconds(86400)); user.setPremiumExpiresAt(Instant.parse("2030-02-28T10:00:00Z"));
        var repository=(UserRepository)Proxy.newProxyInstance(UserRepository.class.getClassLoader(),new Class[]{UserRepository.class},(proxy,method,values)->switch(method.getName()) {
            case "findByIdForUpdate","findById" -> Optional.of(user);
            case "save" -> values[0];
            default -> throw new UnsupportedOperationException(method.getName());
        });
        var grants=new PremiumGrantService(repository);
        long consumed=jdbc.queryForObject("SELECT COUNT_BIG(*) FROM tnenglish_literacy.reading.reading_ai_usage WHERE user_id=?",Long.class,USER);
        grants.grantPremium(USER,PremiumPackage.ONE_MONTH,now);
        check(user.getPremiumExpiresAt().equals(Instant.parse("2030-03-28T10:00:00Z")),"renewal extends from active expiry by calendar month");
        check(consumed==jdbc.queryForObject("SELECT COUNT_BIG(*) FROM tnenglish_literacy.reading.reading_ai_usage WHERE user_id=?",Long.class,USER),"renewal never clears daily usage");
        check(!user.hasActivePremium(user.getPremiumExpiresAt()),"expires at exact boundary");
        user.setPremiumExpiresAt(now.minusSeconds(1));
        grants.grantPremium(USER,PremiumPackage.THREE_MONTHS,now);
        check(user.getPremiumExpiresAt().equals(Instant.parse("2030-04-30T10:00:00Z")),"expired reactivation starts at now, calendar months");
        check(consumed==jdbc.queryForObject("SELECT COUNT_BIG(*) FROM tnenglish_literacy.reading.reading_ai_usage WHERE user_id=?",Long.class,USER),"reactivation never clears daily usage");
        System.out.println("PASS: "+checks+" backend assertions (compiled current allowance/catalog source; Identity renewal runtime)");
    }
}
