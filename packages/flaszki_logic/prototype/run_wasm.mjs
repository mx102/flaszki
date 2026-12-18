// PROTOTYPE runner: node prototype/run_wasm.mjs <dir-with-ob.mjs+ob.wasm>
import { readFile } from 'node:fs/promises';
const dir = process.argv[2];
const m = await import(`${dir}/ob.mjs`);
const app = await m.compile(await readFile(`${dir}/ob.wasm`));
const inst = await app.instantiate({});
inst.invokeMain();
