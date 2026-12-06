// Explicit opt-in: tests create and remove ONLY an isolated, unmounted SQL container.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');
const root = path.resolve(__dirname, '../..');
process.chdir(root);
if (process.env.RUN_DISPOSABLE_SQL_TESTS !== 'YES') throw new Error('Set RUN_DISPOSABLE_SQL_TESTS=YES');
const javaHome = process.env.JAVA_HOME;
if (!javaHome) throw new Error('JAVA_HOME required (JDK21+)');
const name = 'tnenglish-premium-policy-test';
const password = 'Test!' + crypto.randomBytes(18).toString('hex') + 'Aa1';
let owned = false;
function exec(binary,args,options={}) {
  try { return execFileSync(binary,args,{cwd:root,encoding:'utf8',stdio:['ignore','pipe','pipe'],...options}); }
  catch(e) { throw new Error(binary+' failed\n'+(e.stdout||'')+'\n'+(e.stderr||'')); }
}
function sql(file, variables={}) {
  return exec('docker',['exec','-e','SQLCMDPASSWORD='+password,name,'/opt/mssql-tools18/bin/sqlcmd','-S','localhost','-U','sa','-C','-b','-f','65001','-W','-i','/bootstrap/'+file,...(Object.keys(variables).length?['-v',...Object.entries(variables).map(([k,v])=>k+'='+v)]:['-x'])]);
}
async function start() {
  exec('docker',['run','-d','--name',name,'--hostname','premium-policy-test','--memory','3g','--cpus','2','-p','127.0.0.1:11434:1433',
    '-e','ACCEPT_EULA=Y','-e','MSSQL_PID=Developer','-e','MSSQL_SA_PASSWORD='+password,
    '--mount','type=bind,source='+path.join(root,'dbchangelog')+',target=/bootstrap,readonly',
    'mcr.microsoft.com/mssql/server:2022-latest']);
  owned=true;
  const until=Date.now()+180000;
  let ready=0;
  while(ready<3) {
    try {
      const output=sql('227_premium_test_sql_ready.sql');
      if(!output.includes('PREMIUM_TEST_SQL_READY')) throw new Error('SQL readiness marker missing');
      ready++;
    } catch(e) {
      ready=0;
      if(Date.now()>until) throw e;
    }
    if(ready<3) await new Promise(resolve=>setTimeout(resolve,2000));
  }
  console.log('Disposable SQL system databases and tempdb ready (three successful probes)');
}
function remove() { if(owned) { exec('docker',['rm','-f',name]); owned=false; } }
function expectRejected(file,vars,label) {
  let rejected=false;
  const expected = file.startsWith('214_') ? 'Msg 51214,' : 'Msg 51221,';
  try { sql(file,vars); } catch(e) {
    if (!e.message.includes(expected)) throw e;
    rejected=true;
    console.log('Expected refusal: '+label+' ('+expected+')');
  }
  if(!rejected) throw new Error('Unsafe script accepted: '+label);
}
async function main() {
  // Refuse to adopt/delete an existing container, including one left for human inspection.
  if(exec('docker',['ps','-a','--filter','name=^/'+name+'$','--format','{{.Names}}']).trim()) throw new Error('Test container already exists; inspect manually');
  const lib=path.join(root,'.local/premium-runtime/BOOT-INF/lib');
  const platform=path.join(root,'.local/premium-runtime/BOOT-INF/classes');
  const identity=path.join(root,'.local/premium-identity/BOOT-INF/classes');
  const out=path.join(root,'.local/premium-test-classes'); fs.mkdirSync(out,{recursive:true});
  const cp=[out,platform,identity,...fs.readdirSync(lib).filter(f=>f.endsWith('.jar')).map(f=>path.join(lib,f))].join(path.delimiter);
  exec(path.join(javaHome,'bin/javac.exe'),['--release','21','-proc:none','-cp',cp,'-d',out,
    'services/platform-service/src/main/java/com/example/tnenglish/ai/AiAllowanceService.java',
    'services/platform-service/src/main/java/com/example/tnenglish/service/PlanCatalogService.java',
    'tools/premium-allowances/AllowanceRegression.java']);
  console.log('Compiled current AiAllowanceService, PlanCatalogService and regression runner (--release 21)');
  function java(mode) { console.log(exec(path.join(javaHome,'bin/java.exe'),['-cp',cp,'AllowanceRegression',mode],{env:{...process.env,MSSQL_SA_PASSWORD:password,DISPOSABLE_SQL_ONLY:'YES',PREMIUM_TEST_JDBC_URL:'jdbc:sqlserver://127.0.0.1:11434;databaseName=tnenglish;encrypt=false;trustServerCertificate=true'}})); }
  const vars={ExpectedServer:'premium-policy-test',BackupVerified:'YES'};
  try {
    await start();
    console.log(sql('206_docker_bootstrap_current.sql'));
    console.log(sql('207_bootstrap_v6_verify_readonly.sql'));
    java('before');
    console.log(sql('225_premium_policy_backup.sql',{ExpectedServer:'premium-policy-test'}));
    expectRejected('214_premium_daily_allowances.sql',{...vars,ExpectedServer:'wrong-server'},'wrong instance');
    expectRejected('214_premium_daily_allowances.sql',{...vars,BackupVerified:'NO'},'missing verified backup');
    console.log(sql('214_premium_daily_allowances.sql',vars));
    console.log(sql('214_premium_daily_allowances.sql',vars));
    java('after');
    sql('224_premium_allowance_regression_fixture.sql',{Scenario:'conflict'});
    expectRejected('214_premium_daily_allowances.sql',vars,'administrator revision changed');
    sql('224_premium_allowance_regression_fixture.sql',{Scenario:'restore'});
    console.log(sql('223_premium_daily_allowances_rollback.sql',{ExpectedServer:'premium-policy-test',RollbackApproved:'YES'}));
    console.log(sql('224_premium_allowance_regression_fixture.sql',{Scenario:'rollback-verify'}));
    expectRejected('214_premium_daily_allowances.sql',vars,'replay after rollback');
    // Fresh v7 must not overwrite an existing v6 READY database.
    expectRejected('221_docker_bootstrap_current.sql',{},'bootstrap onto used/old-version DB');
    remove();
    await start();
    console.log(sql('221_docker_bootstrap_current.sql'));
    console.log(sql('222_bootstrap_v7_verify_readonly.sql'));
    console.log(sql('221_docker_bootstrap_current.sql'));
    console.log(sql('222_bootstrap_v7_verify_readonly.sql'));
    console.log('PASS: migration, repeat/guards, rollback, retained usage, fresh v7 bootstrap and repeat. No production DB touched.');
  } finally { remove(); }
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
