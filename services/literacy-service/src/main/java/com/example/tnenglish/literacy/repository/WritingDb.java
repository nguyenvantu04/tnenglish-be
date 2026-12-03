package com.example.tnenglish.literacy.repository;
import com.example.tnenglish.literacy.exception.WritingFailure;
import com.example.tnenglish.literacy.dto.WritingModels.Receipt;
import com.fasterxml.jackson.databind.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import java.util.function.Supplier;
@Component
public class WritingDb {
 public final JdbcTemplate jdbc;public final ObjectMapper json;private final TransactionTemplate tx;
 public WritingDb(@org.springframework.beans.factory.annotation.Qualifier("writingJdbc") JdbcTemplate jdbc,ObjectMapper json,@org.springframework.beans.factory.annotation.Qualifier("writingTransactions") PlatformTransactionManager manager){this.jdbc=jdbc;this.json=json;tx=new TransactionTemplate(manager);}
 public <T>T transaction(Supplier<T> operation){return tx.execute(status->operation.get());}
 public String encode(Object value){try{return json.writeValueAsString(value);}catch(Exception e){throw new WritingFailure(400,"WRITING_REQUEST_INVALID");}}
 public <T>T decode(String value,Class<T> type){try{return json.readValue(value,type);}catch(Exception e){throw new WritingFailure(503,"WRITING_SCHEMA_UNSUPPORTED");}}
 public static UUID uuid(Object v){return v==null?null:UUID.fromString(v.toString());}
 public static long number(Map<String,Object> r,String k){return ((Number)r.get(k)).longValue();}
 public static String text(Map<String,Object> r,String k){Object v=r.get(k);return v instanceof java.sql.Timestamp t?t.toInstant().toString():Objects.toString(v,null);}
 public String hash(String value){try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));}catch(Exception e){throw new IllegalStateException(e);}}
 private JsonNode sorted(JsonNode node){if(node.isObject()){var out=json.createObjectNode();var names=new TreeSet<String>();node.fieldNames().forEachRemaining(names::add);names.forEach(n->out.set(n,sorted(node.get(n))));return out;}if(node.isArray()){var out=json.createArrayNode();node.forEach(n->out.add(sorted(n)));return out;}return node;}
 public void lock(String scope){Integer code=jdbc.execute(c->{try(var begin=c.createStatement()){begin.execute("IF @@TRANCOUNT=0 BEGIN TRANSACTION");}var s=c.prepareCall("{? = call sys.sp_getapplock(?,?,?,?,?)}");s.registerOutParameter(1,java.sql.Types.INTEGER);s.setString(2,"writing:"+scope);s.setString(3,"Exclusive");s.setString(4,"Transaction");s.setInt(5,5000);s.setString(6,"public");return s;},(org.springframework.jdbc.core.CallableStatementCallback<Integer>)s->{s.execute();return s.getInt(1);});if(code==null||code<0)throw new WritingFailure(503,"WRITING_BUSY");}
 public Receipt operation(String user,String action,String resource,String key,Object body,Supplier<Receipt> mutation){
  if(key==null||!key.matches("[A-Za-z0-9_-]{8,100}"))throw new WritingFailure(400,"WRITING_OPERATION_KEY_REQUIRED");
  String digest=hash(encode(sorted(json.valueToTree(body))));
  var rows=jdbc.queryForList("SELECT request_hash,receipt_json FROM writing.writing_operations WHERE user_id=? AND action=? AND resource_id=? AND operation_key=?",user,action,resource,key);
  if(!rows.isEmpty()){if(!digest.equals(text(rows.getFirst(),"request_hash")))throw new WritingFailure(409,"WRITING_KEY_REUSED");return decode(text(rows.getFirst(),"receipt_json"),Receipt.class);}
  Receipt r=mutation.get();jdbc.update("INSERT writing.writing_operations(user_id,action,resource_id,operation_key,request_hash,receipt_json) VALUES(?,?,?,?,?,?)",user,action,resource,key,digest,encode(r));return r;
 }
 public static void page(int page,int size){if(page<0||size<1||size>100||(long)page*size>1000000)throw new WritingFailure(400,"WRITING_REQUEST_INVALID");}
 public static void revision(long actual,long expected){if(actual!=expected)throw new WritingFailure(409,"WRITING_REVISION_CONFLICT");}
}
