package com.example.tnenglish.common.ai;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.*;
import java.util.function.Supplier;

/** Opt-in registry, same SQL Server only. Immutable versions; no key is returned to Admin. */
public final class AiConnectionRegistry {
    public static final List<String> TASKS = AiCapabilities.TASKS;
    private static final String DB = "tnenglish.dbo.";
    private final JdbcTemplate jdbc;
    private final TransactionTemplate tx;
    private final Path keyFile;
    private final String configuredKey;
    private final boolean enabled;
    private final Map<String,Optional<Provider>> pinned = new java.util.concurrent.ConcurrentHashMap<>();
    private AiRegistryClient owner;
    private static final ThreadLocal<Map<String,Optional<Provider>>> scope = new ThreadLocal<>();
    public static final class Scope implements AutoCloseable {
        private final Map<String,Optional<Provider>> previous;
        private Scope() { previous=scope.get(); scope.set(new HashMap<>()); }
        @Override public void close() { if(previous==null) scope.remove(); else scope.set(previous); }
    }
    /** One immutable provider snapshot per HTTP request or claimed worker job, never inherited by pool threads. */
    public static Scope openScope() { return new Scope(); }
    public void useOwner(AiRegistryClient owner) { this.owner=owner; }
    public AiRegistryClient ownerClient() { return owner; }
    public record Provider(String baseUrl, String apiKey, String model, String versionId,
                           String capability, String region, String voice, String apiSecret, String agentName) {
        @Override public String toString() { return "Provider[credentials=REDACTED]"; }
    }
    public record View(String id, String name, String capability, String baseUrl, String model, Instant createdAt,
                       String region, String voice, String agentName) {}
    public record Binding(String task, String connectionId, long revision) {}
    public record Create(String name, String baseUrl, String model, String apiKey, String capability,
                         String region, String voice, String apiSecret, String agentName) {
        @Override public String toString() { return "Create[credentials=REDACTED]"; }
    }
    public AiConnectionRegistry(JdbcTemplate jdbc, PlatformTransactionManager manager, String keyFile, boolean enabled) {
        this(jdbc,manager,keyFile,enabled,"");
    }
    public AiConnectionRegistry(JdbcTemplate jdbc, PlatformTransactionManager manager, String keyFile, boolean enabled, String configuredKey) {
        this.jdbc=jdbc; this.tx=new TransactionTemplate(manager); this.keyFile=Path.of(keyFile); this.enabled=enabled;
        this.configuredKey=clean(configuredKey);
    }
    public boolean enabled() { return enabled; }
    /** Observation only: must not resolve/decrypt or change the consumer's pinned provider. */
    public boolean pinnedKnown(String task) { return pinned.containsKey(task); }
    public String pinnedConnectionId(String task) {
        var local=scope.get();
        var provider = local!=null && local.containsKey(task)?local.get(task):pinned.get(task);
        return provider == null ? null : provider.map(Provider::versionId).orElse(null);
    }
    /** Null only means explicitly unassigned/disabled. DB/key failures must never silently switch providers. */
    public Provider resolve(String task) {
        requireTask(task);
        if (!enabled) return null;
        var local=scope.get();
        if(local!=null && local.containsKey(task)) return local.get(task).orElse(null);
        if(owner!=null) {
            var snapshot=owner.snapshot(Map.of());
            for(String owned:TASKS.stream().filter(t->t.startsWith(owner.module()+".")).toList()) {
                var value=Optional.ofNullable(snapshot.enabled()?snapshot.providers().get(owned):null);
                if(local!=null) local.putIfAbsent(owned,value);
                pinned.put(owned,value);
            }
            return local==null?(snapshot.enabled()?snapshot.providers().get(task):null):local.getOrDefault(task,Optional.empty()).orElse(null);
        }
        var value=load(task);
        if(local!=null) local.put(task,value);
        pinned.put(task,value);
        return value.orElse(null);
    }
    /** Restore an immutable connection version saved with a session/job, not the current assignment. */
    public void pinVersions(Map<String,String> versions) {
        if(versions.isEmpty()) return;
        if(scope.get()==null) throw new IllegalStateException("AI version pin requires an operation scope");
        for(String task:versions.keySet()) requireTask(task);
        if(!enabled) {
            if(versions.values().stream().anyMatch(v->v!=null && !v.isBlank())) throw unavailable();
            versions.keySet().forEach(task->scope.get().put(task,Optional.empty()));
            return;
        }
        Map<String,Provider> values;
        if(owner!=null) values=owner.snapshot(versions).providers();
        else {
            values=new HashMap<>();
            versions.forEach((task,id)->{ if(id!=null && !id.isBlank()) values.put(task,version(task,id)); });
        }
        versions.forEach((task,id)->{
            Provider provider=values.get(task);
            if(id!=null && !id.isBlank() && (provider==null || !id.equalsIgnoreCase(provider.versionId()))) throw unavailable();
            scope.get().put(task,Optional.ofNullable(provider));
        });
    }
    public Provider version(String task,String id) {
        requireTask(task);
        try {
            UUID.fromString(id);
            var rows=jdbc.query("SELECT id,base_url,encrypted_key,model,capability,region,voice,encrypted_secret,agent_name FROM "+DB+"ai_connection_versions WHERE id=CONVERT(uniqueidentifier,?)",
                    (r,n)-> {
                        if(!AiCapabilities.compatible(task,r.getString(5))) throw incompatible();
                        String stored=r.getString(1),secret=r.getString(8);
                        return new Provider(r.getString(2),decrypt(stored,r.getString(3)),r.getString(4),stored,
                                r.getString(5),r.getString(6),r.getString(7),secret==null?"":decrypt(stored+":secret",secret),r.getString(9));
                    },id);
            if(rows.size()!=1) throw unavailable();
            return rows.getFirst();
        } catch(RuntimeException ex) { throw unavailable(); }
    }
    /** Admin-only caller: decrypt an exact immutable version without resolving or pinning any task. */
    public Provider connectionForProbe(String id) {
        if(owner!=null) throw unavailable();
        try { UUID.fromString(id); } catch(RuntimeException ex) { throw invalid(); }
        try {
            var rows=jdbc.query("SELECT id,base_url,encrypted_key,model,capability,region,voice,encrypted_secret,agent_name FROM "+DB+"ai_connection_versions WHERE id=CONVERT(uniqueidentifier,?)",
                    (r,n)-> {
                        String stored=r.getString(1),secret=r.getString(8);
                        return new Provider(r.getString(2),decrypt(stored,r.getString(3)),r.getString(4),stored,
                                r.getString(5),r.getString(6),r.getString(7),secret==null?"":decrypt(stored+":secret",secret),r.getString(9));
                    },id);
            if(rows.isEmpty()) throw new ResponseStatusException(HttpStatus.NOT_FOUND,"AI_REGISTRY_NOT_FOUND");
            return rows.getFirst();
        } catch(ResponseStatusException ex) { throw ex; }
        catch(RuntimeException ex) { throw unavailable(); }
    }
    /** Owner-only, serialized with admin binding writes for a coherent module snapshot. */
    public Map<String,Provider> moduleSnapshot(String module,Map<String,String> versions) {
        if(owner!=null) throw unavailable();
        return tx.execute(status->{
            jdbc.queryForObject("SELECT id FROM "+DB+"ai_registry_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1",Integer.class);
            Map<String,Provider> result=new HashMap<>();
            for(String task:TASKS.stream().filter(t->t.startsWith(module+".")).toList()) {
                Provider provider;
                if(versions.containsKey(task)) {
                    String id=versions.get(task);
                    provider=id==null||id.isBlank()?null:version(task,id);
                } else provider=enabled?load(task).orElse(null):null;
                if(provider!=null) result.put(task,provider);
            }
            return result;
        });
    }
    private Optional<Provider> load(String task) {
        try {
            var rows=jdbc.query("SELECT c.id,c.base_url,c.encrypted_key,c.model,c.capability,c.region,c.voice,c.encrypted_secret,c.agent_name FROM "+DB+"ai_task_bindings b JOIN "+DB+
                    "ai_connection_versions c ON c.id=b.connection_id WHERE b.task=?",
                    (r,n)-> {
                        if (!AiCapabilities.compatible(task,r.getString(5))) throw incompatible();
                        String id=r.getString(1), secret=r.getString(8);
                        return new Provider(r.getString(2),decrypt(id,r.getString(3)),r.getString(4),id,
                                r.getString(5),r.getString(6),r.getString(7),secret==null?"":decrypt(id+":secret",secret),r.getString(9));
                    }, task);
            return rows.isEmpty()?Optional.empty():Optional.of(rows.getFirst());
        } catch (RuntimeException ex) { throw unavailable(); }
    }
    public <T> T select(String task, Supplier<T> legacy, java.util.function.Function<Provider,T> selected) {
        Provider provider=resolve(task); return provider==null?legacy.get():selected.apply(provider);
    }
    public List<View> connections() {
        return jdbc.query("SELECT id,name,capability,base_url,model,created_at,region,voice,agent_name FROM "+DB+"ai_connection_versions ORDER BY created_at DESC",
                (r,n)->new View(r.getString(1),r.getString(2),r.getString(3),r.getString(4),r.getString(5),
                        r.getObject(6,java.time.LocalDateTime.class).toInstant(java.time.ZoneOffset.UTC),r.getString(7),r.getString(8),r.getString(9)));
    }
    public List<Binding> bindings() {
        var saved=jdbc.query("SELECT task,connection_id,revision FROM "+DB+"ai_task_bindings",
                (r,n)->new Binding(r.getString(1),r.getString(2),r.getLong(3)));
        return TASKS.stream().map(t->saved.stream().filter(b->b.task().equals(t)).findFirst().orElse(new Binding(t,null,0))).toList();
    }
    public View create(Create request, String actor) {
        if(request==null) throw invalid();
        String capability=AiCapabilities.type(request.capability());
        String name=clean(request.name()), base=endpoint(request.baseUrl(),capability), model=clean(request.model()), key=clean(request.apiKey());
        String region=clean(request.region()),voice=clean(request.voice()),secret=clean(request.apiSecret()),agent=clean(request.agentName());
        if(name.isEmpty()||name.length()>100||model.length()>160||key.isEmpty()||key.length()>2000
                ||region.length()>80||voice.length()>160||secret.length()>2000||agent.length()>100
                ||List.of(name,model,key,region,voice,secret,agent).stream().anyMatch(v->v.chars().anyMatch(Character::isISOControl))) throw invalid();
        if(!Set.of("LIVEKIT","AZURE_PRONUNCIATION").contains(capability)&&model.isEmpty()) throw invalid();
        if(capability.equals("LIVEKIT")&&(secret.length()<32||agent.isEmpty())) throw invalid();
        String id=UUID.randomUUID().toString();
        String encrypted=encrypt(id,key),encryptedSecret=secret.isEmpty()?null:encrypt(id+":secret",secret);
        return tx.execute(s->{
            jdbc.update("INSERT "+DB+"ai_connection_versions(id,name,capability,base_url,model,encrypted_key,created_by,region,voice,encrypted_secret,agent_name) VALUES(CONVERT(uniqueidentifier,?),?,?,?,?,?,?,?,?,?,?)",
                    id,name,capability,base,model,encrypted,actor,region,voice,encryptedSecret,agent);
            audit("CREATE_VERSION",null,id,actor);
            return connections().stream().filter(v->v.id().equalsIgnoreCase(id)).findFirst().orElseThrow();
        });
    }
    public void bind(String task,String connectionId,long revision,String actor) {
        requireTask(task);
        if(revision<0) throw invalid();
        String id=clean(connectionId);
        if(!id.isEmpty()) try { UUID.fromString(id); } catch(IllegalArgumentException ex) { throw invalid(); }
        tx.executeWithoutResult(s->{
            jdbc.queryForObject("SELECT id FROM "+DB+"ai_registry_mutex WITH(UPDLOCK,HOLDLOCK) WHERE id=1",Integer.class);
            var existing=bindings().stream().filter(b->b.task().equals(task)).findFirst().orElseThrow();
            if(existing.revision()!=revision) throw new ResponseStatusException(HttpStatus.CONFLICT,"AI_REGISTRY_REVISION_CONFLICT");
            if(!id.isEmpty()&&jdbc.queryForObject("SELECT COUNT(*) FROM "+DB+"ai_connection_versions WHERE id=CONVERT(uniqueidentifier,?) AND capability=?",Integer.class,id,AiCapabilities.TASK_TYPES.get(task))!=1) throw incompatible();
            if(jdbc.update("UPDATE "+DB+"ai_task_bindings SET connection_id=CONVERT(uniqueidentifier,?),revision=revision+1,updated_by=?,updated_at=SYSUTCDATETIME() WHERE task=?",id.isEmpty()?null:id,actor,task)==0)
                jdbc.update("INSERT "+DB+"ai_task_bindings(task,connection_id,revision,updated_by) VALUES(?,CONVERT(uniqueidentifier,?),1,?)",task,id.isEmpty()?null:id,actor);
            audit("BIND_TASK",task,id.isEmpty()?null:id,actor);
        });
    }
    private void audit(String action,String task,String id,String actor) {
        jdbc.update("INSERT "+DB+"ai_registry_audit(action,task,connection_id,actor) VALUES(?,?,CONVERT(uniqueidentifier,?),?)",action,task,id,actor);
    }
    private String encrypt(String id,String raw) {
        try {
            byte[] nonce=new byte[12]; new SecureRandom().nextBytes(nonce);
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE,masterKey(),new GCMParameterSpec(128,nonce));
            cipher.updateAAD(id.toLowerCase(Locale.ROOT).getBytes(StandardCharsets.UTF_8));
            byte[] ciphertext=cipher.doFinal(raw.getBytes(StandardCharsets.UTF_8));
            byte[] packed=new byte[nonce.length+ciphertext.length];
            System.arraycopy(nonce,0,packed,0,nonce.length); System.arraycopy(ciphertext,0,packed,nonce.length,ciphertext.length);
            return Base64.getEncoder().encodeToString(packed);
        } catch(Exception ex) { throw unavailable(); }
    }
    private String decrypt(String id,String encrypted) {
        try {
            byte[] packed=Base64.getDecoder().decode(encrypted);
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE,masterKey(),new GCMParameterSpec(128,Arrays.copyOfRange(packed,0,12)));
            cipher.updateAAD(id.toLowerCase(Locale.ROOT).getBytes(StandardCharsets.UTF_8));
            return new String(cipher.doFinal(packed,12,packed.length-12),StandardCharsets.UTF_8);
        } catch(Exception ex) { throw unavailable(); }
    }
    private SecretKeySpec masterKey() throws Exception {
        // Explicit configuration takes precedence; invalid keys must fail, not silently fall back.
        // Never auto-generate or replace encryption keys on save.
        String encoded=configuredKey.isEmpty()?Files.readString(keyFile).strip():configuredKey;
        byte[] bytes=Base64.getDecoder().decode(encoded);
        if(bytes.length!=32) throw new IllegalStateException();
        return new SecretKeySpec(bytes,"AES");
    }
    private static String endpoint(String raw,String capability) {
        String value=clean(raw);
        if(capability.equals("LIVEKIT")) {
            if(value.startsWith("wss://")) return endpoint("https://"+value.substring(6),"TEXT_LLM").replaceFirst("^https://","wss://");
            if(value.matches("ws://(localhost|127\\.0\\.0\\.1)(:\\d{1,5})?/?")) return value.replaceAll("/+$","");
            throw invalid();
        }
        if(value.length()>300||value.contains("\\")||value.chars().anyMatch(Character::isISOControl)) throw invalid();
        try {
            URI uri=URI.create(value);
            String host=uri.getHost();
            if(host==null||uri.getUserInfo()!=null||uri.getQuery()!=null||uri.getFragment()!=null
                    ||!("https".equals(uri.getScheme())||("http".equals(uri.getScheme())&&(Set.of("localhost","127.0.0.1").contains(host)||trustedOrigin(uri))))) throw invalid();
            return value.replaceAll("/+$","");
        } catch(IllegalArgumentException ex) { throw invalid(); }
    }
    private static boolean trustedOrigin(URI uri) {
        String trusted=System.getenv("TNENGLISH_AI_TRUSTED_HTTP_ORIGINS");
        if(trusted==null) return false;
        String origin="http://"+uri.getHost()+":"+(uri.getPort()<0?80:uri.getPort());
        for(String item:trusted.split(",")) {
            try {
                URI allowed=URI.create(item.strip());
                if("http".equals(allowed.getScheme())&&allowed.getHost()!=null&&allowed.getUserInfo()==null
                        &&allowed.getQuery()==null&&allowed.getFragment()==null
                        &&(allowed.getPath()==null||allowed.getPath().isEmpty()||allowed.getPath().equals("/"))
                        &&origin.equalsIgnoreCase("http://"+allowed.getHost()+":"+(allowed.getPort()<0?80:allowed.getPort()))) return true;
            } catch(IllegalArgumentException ignored) {}
        }
        return false;
    }
    private static void requireTask(String task) { if(!TASKS.contains(task)) throw invalid(); }
    private static String clean(String raw) { return raw==null?"":raw.strip(); }
    private static ResponseStatusException incompatible() { return new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_REGISTRY_CAPABILITY_MISMATCH"); }
    private static ResponseStatusException invalid() { return new ResponseStatusException(HttpStatus.BAD_REQUEST,"AI_REGISTRY_INVALID"); }
    private static ResponseStatusException unavailable() { return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"AI_REGISTRY_UNAVAILABLE"); }
}
