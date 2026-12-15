import assert from 'node:assert/strict';
import { execFileSync, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { parseReleaseNotesPreflight } from '../release_notes_preflight.mjs';
import { createReleaseArtifact } from '../release_artifact.mjs';

const repository = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const result = { schemaVersion: 1, platform: 'android', versionName: '0.9.0', buildNumber: 100, confirmedRevision: 3 };
const artifact = createReleaseArtifact({ versionName: '0.9.0', buildNumber: 100, sizeBytes: 12, sha256: 'a'.repeat(64) });

test('只接受精确身份和整数确认revision，不回显远程内容', () => {
  assert.equal(parseReleaseNotesPreflight(JSON.stringify(result), '0.9.0', 100), 3);
  for (const changed of [null, [], {}, { ...result, schemaVersion: 2 },
    { ...result, platform: 'ios' }, { ...result, versionName: '0.9.1' },
    { ...result, buildNumber: 101 }, { ...result, buildNumber: '100' },
    ...[0, -1, 1.5, '3', 2147483647].map(confirmedRevision => ({ ...result, confirmedRevision })),
  ]) {
    assert.throws(() => parseReleaseNotesPreflight(JSON.stringify(changed), '0.9.0', 100));
  }
  assert.throws(() => parseReleaseNotesPreflight('private-remote-output', '0.9.0', 100), error =>
    !error.message.includes('private-remote-output'));
});

function fixture({ mode = '', first = result, second = result, sshFailure = false, promoteFailure = false,
  legacyServer = false, upload = artifact, stubBuild = true, skipChecks = true, downloadMode, directContract = false } = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'wenyou-release-notes-'));
  const tool = path.join(root, 'tool');
  const bin = path.join(root, 'bin');
  const log = path.join(root, 'calls.log');
  fs.mkdirSync(tool);
  fs.mkdirSync(bin);
  fs.mkdirSync(path.join(root, 'contracts'));
  fs.writeFileSync(path.join(root, 'contracts/openapi.json'), JSON.stringify({
    paths: directContract ? {
      '/api/v1/mobile-releases/android/download': { get: { operationId: 'mobileReleasesAndroidDownload' } },
    } : {},
  }));
  fs.writeFileSync(path.join(root, 'pubspec.yaml'), 'name: fixture\nversion: 0.9.0+100\n');
  fs.writeFileSync(path.join(root, 'first.json'), JSON.stringify(first));
  fs.writeFileSync(path.join(root, 'second.json'), JSON.stringify(second));
  fs.copyFileSync(path.join(repository, 'tool/release_notes_preflight.mjs'), path.join(tool, 'release_notes_preflight.mjs'));
  fs.copyFileSync(path.join(repository, 'tool/release_artifact.mjs'), path.join(tool, 'release_artifact.mjs'));
  let source = fs.readFileSync(path.join(repository, 'tool/release-mobile-from-local.sh'), 'utf8');
  if (stubBuild) {
    // 只替换耗时的构建/签名实现；执行真实参数解析、预检和晋级编排。
    const start = source.indexOf('build_android() {');
    const end = source.indexOf('\npublish_android() {', start);
    assert.ok(start > 0 && end > start);
    source = source.slice(0, start) + `build_android() {
      echo build >> "$FIXTURE_LOG"
      ANDROID_RELEASE_APK="$PROJECT_DIR/fixture.apk"
      ANDROID_RELEASE_SHA256="$PROJECT_DIR/fixture.sha256"
      ANDROID_RELEASE_MANIFEST="$PROJECT_DIR/fixture.json"
    }
` + source.slice(end);
  }
  fs.writeFileSync(path.join(tool, 'release.sh'), source);
  fs.writeFileSync(path.join(tool, 'upload_android_release.mjs'), `import fs from 'node:fs';
    fs.appendFileSync(process.env.FIXTURE_LOG, 'upload\\n');
    console.log(JSON.stringify(${JSON.stringify(upload)}));`);
  fs.writeFileSync(path.join(bin, 'npm'), '#!/usr/bin/env bash\necho npm >> "$FIXTURE_LOG"\n');
  fs.writeFileSync(path.join(bin, 'flutter'), '#!/usr/bin/env bash\necho flutter >> "$FIXTURE_LOG"\nexit 88\n');
  fs.writeFileSync(path.join(bin, 'ssh'), `#!/usr/bin/env bash
    if [ -n "\${WENYOU_RELEASE_S3_ACCESS_KEY_ID:-}" ] || [ -n "\${WENYOU_RELEASE_S3_SECRET_ACCESS_KEY:-}" ]; then
      echo credential-leak >> "$FIXTURE_LOG"; exit 71;
    fi
    echo "ssh $*" >> "$FIXTURE_LOG"
    if [[ "$*" ${downloadMode === 'direct' ? '==' : '!='} *'--gateway '* ]]; then echo wrong-mode >> "$FIXTURE_LOG"; exit 72; fi
    ${legacyServer ? 'exit 2' : ''}
    if [[ "$*" == *--preflight* ]]; then
      ${sshFailure ? 'exit 37' : ''}
      if [ -f "$FIXTURE_ROOT/called" ]; then cat "$FIXTURE_ROOT/second.json"; else
        touch "$FIXTURE_ROOT/called"; cat "$FIXTURE_ROOT/first.json"; fi
    elif [[ "$*" != *--notes-revision* ]]; then exit 49;
    else ${promoteFailure ? 'exit 38' : 'exit 0'}; fi
  `);
  fs.writeFileSync(path.join(root, 'run.sh'), '#!/usr/bin/env bash\nexport PATH="$(cygpath -u "$FIXTURE_ROOT")/bin:$PATH"\nexec bash "$FIXTURE_ROOT/tool/release.sh" "$@"\n');
  try {
    const args = [path.join(root, 'run.sh'), '--version', '0.9.0', '--build', '100', '--platform', 'android'];
    if (skipChecks) args.push('--skip-checks');
    if (mode) args.push(mode);
    const gitExecPath = execFileSync('git', ['--exec-path'], { encoding: 'utf8' }).trim();
    const bashPath = path.resolve(gitExecPath, '../../../bin/bash.exe');
    const run = spawnSync(bashPath, args, {
      cwd: root, encoding: 'utf8', timeout: 30000,
      env: { ...process.env, FIXTURE_ROOT: root.replaceAll('\\', '/'), FIXTURE_LOG: log.replaceAll('\\', '/'), WENYOU_RELEASE_SSH_TARGET: 'fixture.invalid', ANDROID_SDK_ROOT: root,
        WENYOU_RELEASE_ANDROID_DOWNLOAD_MODE: downloadMode,
        WENYOU_RELEASE_S3_ACCESS_KEY_ID: 'fixture-key', WENYOU_RELEASE_S3_SECRET_ACCESS_KEY: 'fixture-secret' },
    });
    if (run.error) throw run.error;
    return { ...run, calls: fs.existsSync(log) ? fs.readFileSync(log, 'utf8') : '' };
  } finally {
    assert.ok(path.resolve(root).startsWith(path.resolve(os.tmpdir()) + path.sep));
    fs.rmSync(root, { recursive: true, force: true });
  }
}

test('直接shell入口预检失败在构建/上传前停止，skip-checks不能绕过', { skip: process.platform !== 'win32' }, () => {
  for (const skipChecks of [false, true]) {
    for (const configuration of [{ sshFailure: true }, { first: { ...result, versionName: 'wrong' } }, { first: {} }]) {
      const run = fixture({ ...configuration, stubBuild: false, skipChecks });
      assert.notEqual(run.status, 0, run.stdout + run.stderr);
      assert.match(run.calls, /--preflight --version 0.9.0 --build 100/, run.stdout + run.stderr);
      assert.doesNotMatch(run.calls, /flutter|upload|npm|--recover/);
    }
  }
});

test('build-only与upload-only不联系预检或晋级', { skip: process.platform !== 'win32' }, () => {
  const build = fixture({ mode: '--build-only' });
  assert.equal(build.status, 0, build.stdout + build.stderr);
  assert.equal(build.calls, 'build\n');
  const upload = fixture({ mode: '--upload-only' });
  assert.equal(upload.status, 0, upload.stdout + upload.stderr);
  assert.match(upload.calls, /upload/);
  assert.doesNotMatch(upload.calls, /ssh|--notes-revision/);
});

test('晋级前复核revision，变化停止，成功携带同一revision', { skip: process.platform !== 'win32' }, () => {
  const changed = fixture({ second: { ...result, confirmedRevision: 4 } });
  assert.notEqual(changed.status, 0, changed.stdout + changed.stderr);
  assert.match(changed.calls, /upload/);
  assert.equal((changed.calls.match(/--preflight/g) ?? []).length, 2);
  assert.doesNotMatch(changed.calls, /--notes-revision/);
  const success = fixture();
  assert.equal(success.status, 0, success.stdout + success.stderr);
  assert.ok(success.calls.indexOf('--preflight') < success.calls.indexOf('build\n'));
  assert.equal((success.calls.match(/--preflight/g) ?? []).length, 2);
  assert.match(success.calls, /--notes-revision 3/);
  assert.equal((success.calls.match(/--gateway/g) ?? []).length, 3);
  assert.match(success.calls, /--gateway --version 0\.9\.0 --build 100 --url https:\/\/wenyou-apk\.cn-nb1\.rains3\.com\/mobile\/android\/wenyou-0\.9\.0-100\.apk --size 12 --sha256 a{64} --notes-revision 3/);
  assert.doesNotMatch(success.calls, /--url https:\/\/wenyou\.site/);
  assert.match(success.stdout, /网关晋级成功: https:\/\/wenyou\.site\/api\/v1\/app-downloads\/android\/100\/file/);
});

test('直连需要明确选择和已同步契约，错误配置在预检、构建和上传前停止', { skip: process.platform !== 'win32' }, () => {
  for (const downloadMode of ['direct', 'invalid']) {
    const rejected = fixture({ downloadMode });
    assert.notEqual(rejected.status, 0);
    assert.equal(rejected.calls, '');
    assert.match(rejected.stderr, /停止发布|下载模式/);
  }
  const defaults = fixture({ directContract: true });
  assert.equal(defaults.status, 0, defaults.stderr);
  assert.equal((defaults.calls.match(/--gateway/g) ?? []).length, 3);
});

test('显式直连保留两次说明复核、源对象身份与失败停止', { skip: process.platform !== 'win32' }, () => {
  const upload = { ...artifact, publicUrl: artifact.legacyUpdateUrl };
  const direct = { downloadMode: 'direct', directContract: true, upload };
  const success = fixture(direct);
  assert.equal(success.status, 0, success.stderr);
  assert.equal((success.calls.match(/--preflight/g) ?? []).length, 2);
  assert.doesNotMatch(success.calls, /--gateway|--recover|credential-leak/);
  assert.ok(success.calls.includes(`--version 0.9.0 --build 100 --url ${upload.publicUrl} --size 12 --sha256 ${upload.sha256} --notes-revision 3`));
  assert.ok(success.stdout.includes(`存储桶直连晋级成功: ${upload.publicUrl}`));
  for (const change of [{ upload: artifact }, { second: { ...result, confirmedRevision: 4 } }, { sshFailure: true }]) {
    const failed = fixture({ ...direct, ...change });
    assert.notEqual(failed.status, 0);
    assert.doesNotMatch(failed.calls, /--gateway|--notes-revision|--recover/);
    assert.doesNotMatch(failed.stdout, /晋级成功/);
  }
});

test('晋级失败保留非零结果且不自动执行恢复', { skip: process.platform !== 'win32' }, () => {
  const failed = fixture({ promoteFailure: true });
  assert.notEqual(failed.status, 0);
  assert.match(failed.calls, /--notes-revision 3/);
  assert.doesNotMatch(failed.calls, /--recover/);
  assert.doesNotMatch(failed.stdout, /网关晋级成功/);
  assert.equal((failed.calls.match(/--notes-revision/g) ?? []).length, 1);
});

test('旧远程入口不支持 gateway 时在构建前停止且不回退旧晋级', { skip: process.platform !== 'win32' }, () => {
  const run = fixture({ legacyServer: true });
  assert.notEqual(run.status, 0);
  assert.match(run.calls, /--gateway --preflight/);
  assert.doesNotMatch(run.calls, /build\n|upload|npm|--notes-revision|--recover/);
});

test('上传输出源身份或公开地址不符时停止，不联系晋级', { skip: process.platform !== 'win32' }, () => {
  for (const upload of [{ ...artifact, bucket: 'images' }, { ...artifact, publicUrl: artifact.legacyUpdateUrl },
    { url: artifact.legacyUpdateUrl, size: 12, sha256: artifact.sha256 }]) {
    const run = fixture({ upload });
    assert.notEqual(run.status, 0);
    assert.match(run.calls, /upload/);
    assert.equal((run.calls.match(/--preflight/g) ?? []).length, 1);
    assert.doesNotMatch(run.calls, /--notes-revision|--recover/);
  }
});
