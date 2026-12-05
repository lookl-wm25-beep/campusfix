import { spawnSync } from 'node:child_process';
const result=spawnSync(process.execPath,['--test','test/api.test.js'],{env:{...process.env,TEST_POSTGRES:'1'},stdio:'inherit'});
process.exitCode=result.status??1;
