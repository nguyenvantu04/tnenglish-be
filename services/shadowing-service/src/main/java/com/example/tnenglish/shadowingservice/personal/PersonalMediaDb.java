package com.example.tnenglish.shadowingservice.personal;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.http.HttpStatus;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.function.Supplier;

@Component
public class PersonalMediaDb {
    final JdbcTemplate jdbc;
    final ObjectMapper json;
    private final TransactionTemplate tx;
    public PersonalMediaDb(JdbcTemplate jdbc, ObjectMapper json, PlatformTransactionManager manager) {
        this.jdbc=jdbc; this.json=json; this.tx=new TransactionTemplate(manager);
    }
    <T> T transaction(Supplier<T> operation) { return tx.execute(s -> operation.get()); }
    void lock(String user) {
        // Row-range lock dùng application lock theo chủ sở hữu, luôn gọi trong transaction.
        Integer code=jdbc.execute(c -> {
            try(var begin=c.createStatement()){begin.execute("IF @@TRANCOUNT=0 BEGIN TRANSACTION");}
            var s=c.prepareCall("{? = call sys.sp_getapplock(?,?,?,?,?)}");
            s.registerOutParameter(1, java.sql.Types.INTEGER);
            s.setString(2,"personal-media:"+user); s.setString(3,"Exclusive");
            s.setString(4,"Transaction"); s.setInt(5,10000); s.setString(6,"public"); return s;
        }, (org.springframework.jdbc.core.CallableStatementCallback<Integer>)s -> {s.execute(); return s.getInt(1);});
        if(code==null || code<0) throw fail(503,"PERSONAL_BUSY");
    }
    String encode(Object value) {
        try {return json.writeValueAsString(value);} catch(Exception e){throw fail(400,"PERSONAL_INVALID");}
    }
    <T> T decode(String value,Class<T> type) {
        try {return json.readValue(value,type);} catch(Exception e){throw fail(503,"PERSONAL_DATA_UNAVAILABLE");}
    }
    static String hash(String value) {return hash(value.getBytes(StandardCharsets.UTF_8));}
    static String hash(byte[] value) {
        try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value));}
        catch(Exception e){throw new IllegalStateException(e);}
    }
    Map<String,Object> operation(String user,String key,String action,String digest,Supplier<Map<String,Object>> mutation) {
        return operation(user,key,action,digest,null,mutation);
    }
    @SuppressWarnings("unchecked")
    Map<String,Object> operation(String user,String key,String action,String digest,UUID mediaId,Supplier<Map<String,Object>> mutation) {
        if(key==null || !key.matches("[A-Za-z0-9_-]{8,100}"))throw fail(400,"PERSONAL_KEY_REQUIRED");
        var rows=jdbc.queryForList("SELECT action,body_hash,receipt_json FROM personal_media_operations WHERE user_id=? AND operation_key=?",user,key);
        if(!rows.isEmpty()) {
            var r=rows.getFirst();
            if(!action.equals(text(r,"action")) || !digest.equals(text(r,"body_hash")))throw fail(409,"PERSONAL_KEY_REUSED");
            Map<String,Object> receipt=decode(text(r,"receipt_json"),Map.class);
            if(Boolean.TRUE.equals(receipt.get("deleted")) && !action.equals("DELETE"))throw fail(410,"PERSONAL_NOT_FOUND");
            return receipt;
        }
        var result=mutation.get();
        UUID scope=mediaId!=null?mediaId:action.equals("CREATE")?UUID.fromString(result.get("id").toString()):null;
        jdbc.update("INSERT personal_media_operations(user_id,operation_key,action,body_hash,receipt_json,media_id) VALUES(?,?,?,?,?,?)",user,key,action,digest,encode(result),scope);
        return result;
    }
    Map<String,Object> owned(String user,UUID id) {
        var rows=jdbc.queryForList("SELECT * FROM personal_media WHERE id=? AND user_id=? AND state<>'DELETED'",id,user);
        if(rows.isEmpty())throw fail(404,"PERSONAL_NOT_FOUND"); return rows.getFirst();
    }
    static long number(Map<String,Object> row,String key) {Object n=row.get(key);return n==null?0:((Number)n).longValue();}
    static double decimal(Map<String,Object> row,String key) {Object n=row.get(key);return n==null?0:((Number)n).doubleValue();}
    static String text(Map<String,Object> row,String key) {
        Object value=row.get(key);
        return value instanceof java.sql.Timestamp t?t.toInstant().toString():Objects.toString(value,null);
    }
    static ResponseStatusException fail(int code,String reason) {return new ResponseStatusException(HttpStatus.valueOf(code),reason);}
}
