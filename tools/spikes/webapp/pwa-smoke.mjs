// Chrome's debugger pipe is private to this child and only loads a local fixture.
import { spawn } from "node:child_process";
import { mkdtemp, readdir, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [chrome, base] = process.argv.slice(2);
if (!process.env.WAYLAND_DISPLAY?.startsWith(process.env.XDG_RUNTIME_DIR + "/jadro.") ||
    !/^http:\/\/127\.0\.0\.1:[0-9]+$/.test(base))
    throw new Error("Use the nested session and a loopback fixture.");
const scratch = await mkdtemp(join(tmpdir(), "jadro-pwa-"));
const app = base + "/bench";
const child = spawn(chrome, [
    "--remote-debugging-pipe", "--no-first-run", "--no-default-browser-check",
    "--disable-background-networking", "--ozone-platform=wayland",
    `--user-data-dir=${scratch}/profile`, app
], {
    stdio: ["ignore", "ignore", "ignore", "pipe", "pipe"],
    env: {...process.env, XDG_DATA_HOME: scratch + "/data",
          XDG_CONFIG_HOME: scratch + "/config", XDG_CACHE_HOME: scratch + "/cache"},
});
const exited = new Promise(resolve => child.once("exit", resolve));
let seq = 0;
let buffer = "";
const pending = new Map();

child.stdio[4].setEncoding("utf8");
child.stdio[4].on("data", chunk => {
    buffer += chunk;
    const frames = buffer.split("\0");
    buffer = frames.pop();
    for (const frame of frames) {
        const message = JSON.parse(frame);
        if (pending.has(message.id)) {
            pending.get(message.id)(message);
            pending.delete(message.id);
        }
    }
});

function call(method, params = {}) {
    return new Promise((resolve, reject) => {
        const id = ++seq;
        const timeout = setTimeout(() => {
            pending.delete(id);
            reject(new Error(method + " timed out"));
        }, 12000);
        pending.set(id, message => {
            clearTimeout(timeout);
            if (message.error) reject(new Error(JSON.stringify(message.error)));
            else resolve(message.result);
        });
        child.stdio[3].write(JSON.stringify({id, method, params}) + "\0");
    });
}

try {
    await call("PWA.install", {manifestId: app, installUrlOrBundleUrl: app});
    console.log("Installed local PWA:", await call("PWA.getOsAppState", {manifestId: app}));
    const launched = await call("PWA.launch", {manifestId: app});
    console.log("Launched target:", Boolean(launched.targetId));
    await new Promise(resolve => setTimeout(resolve, 2000));
    console.log("Scratch desktop entries:", await readdir(scratch + "/data/applications").catch(() => []));
    await call("PWA.uninstall", {manifestId: app});
    await call("Browser.close").catch(() => {});
} finally {
    child.kill();
    await exited;
    await rm(scratch, {recursive: true, force: true});
}
