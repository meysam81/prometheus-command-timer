<h1 align="center">prometheus-command-timer</h1>

<p align="center">
  <strong>Wraps a batch job, cron task or Kubernetes Job and pushes how long it took and whether it failed to a Prometheus Pushgateway, so short-lived jobs show up in your dashboards.</strong>
</p>

<p align="center">
  <a href="https://github.com/meysam81/prometheus-command-timer/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/meysam81/prometheus-command-timer/ci.yml?branch=main&label=CI&logo=githubactions&logoColor=white&style=flat-square"></a>
  <a href="https://github.com/meysam81/prometheus-command-timer/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/meysam81/prometheus-command-timer?label=release&logo=github&style=flat-square"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/meysam81/prometheus-command-timer?style=flat-square"></a>
  <a href="https://developer.mend.io/github/meysam81/prometheus-command-timer"><img alt="Renovate" src="https://img.shields.io/badge/renovate-enabled-1f8b4c?logo=renovatebot&logoColor=white&style=flat-square"></a>
  <br>
  <a href="go.mod"><img alt="Go version" src="https://img.shields.io/github/go-mod/go-version/meysam81/prometheus-command-timer?logo=go&logoColor=white&style=flat-square"></a>
  <a href="#verify-a-download"><img alt="Releases signed with cosign" src="https://img.shields.io/badge/signed-cosign-5b3cc4?logo=sigstore&logoColor=white&style=flat-square"></a>
  <a href="https://github.com/meysam81/prometheus-command-timer/releases"><img alt="Linux, macOS and Windows" src="https://img.shields.io/badge/platform-linux%20%7C%20macos%20%7C%20windows-555555?style=flat-square"></a>
</p>

Prometheus scrapes on an interval. A batch job or a Kubernetes Job that finishes in a minute is
usually gone before the next scrape, so you never see how long it took or whether it failed.
prometheus-command-timer runs your command, then pushes its duration and exit status to a
[Pushgateway](https://github.com/prometheus/pushgateway), which keeps them for Prometheus to
scrape.

```sh
prometheus-command-timer --pushgateway-url http://localhost:9091 --job-name demo \
  --instance-name box1 --labels env=test -- sleep 1
```

This is what the Pushgateway then serves (`/metrics`, shortened to the `demo` job):

```text
# TYPE job_duration_seconds gauge
job_duration_seconds{env="test",instance="box1",job="demo"} 1.375234
# TYPE job_executions_total counter
job_executions_total{env="test",instance="box1",job="demo"} 1
# TYPE job_exit_status gauge
job_exit_status{env="test",instance="box1",job="demo"} 0
# TYPE job_last_execution_timestamp gauge
job_last_execution_timestamp{env="test",instance="box1",job="demo"} 1.796806086e+09
```

The wrapper exits with the exit status of your command, so the job still fails when the command
does. It is one static Go binary with no dependencies.

## Quick start

You need Go and Docker. Start a throwaway Pushgateway:

```sh
docker run -d --name pushgateway -p 9091:9091 prom/pushgateway
```

Install the timer and wrap a command:

```sh
go install github.com/meysam81/prometheus-command-timer@latest
prometheus-command-timer --pushgateway-url http://localhost:9091 --job-name demo -- sleep 1
curl -s localhost:9091/metrics | grep '^job_'
```

Clean up with `docker rm -f pushgateway`.

## Install

- **Go:** `go install github.com/meysam81/prometheus-command-timer@latest`.
- **Release archive:** each [release](https://github.com/meysam81/prometheus-command-timer/releases)
  can carry `prometheus-command-timer-<os>-<arch>.tar.gz` (`.zip` on Windows) for Linux (amd64,
  arm64, i386), macOS (amd64, arm64) and Windows (amd64, arm64, i386), with a `checksums.txt`.
- **install.sh:** detects your OS and architecture, downloads the archive of a release from GitHub
  and extracts the binary. It does not check a checksum.

  ```sh
  curl -sL https://raw.githubusercontent.com/meysam81/prometheus-command-timer/main/install.sh |
    sh -s -- --directory /usr/local/bin --version v<version>
  ```

- **Image:** `ghcr.io/meysam81/prometheus-command-timer` is a `busybox` image whose entrypoint is
  that same `install.sh`. It does not contain the timer; it downloads it into a directory when it
  runs, which is what the [Kubernetes example](#in-a-kubernetes-job) uses. Images exist for
  `linux/amd64` and `linux/arm64`. A `v<version>` tag downloads that release by default.

Two limits. `:latest` is the newest CI build of `main`, not the newest release, and it downloads
the newest release. When the newest release has no files attached, which is the case at the time of
writing, the download fails with a 404 and nothing is installed: name a release that has files
with `--version`, or tag the image. `go install ...@latest` is not affected.

## Usage

```text
prometheus-command-timer [OPTIONS] -- COMMAND [ARGS...]
```

Everything after `--` is the command. There are no environment variables.

| Flag                      | Default                                   | Meaning                                                   |
| ------------------------- | ----------------------------------------- | --------------------------------------------------------- |
| `--pushgateway-url`       |                                           | Pushgateway base URL. Required.                           |
| `--job-name`              |                                           | The `job` label. Required.                                |
| `--instance-name`         | the hostname                              | The `instance` label.                                     |
| `--labels`                |                                           | More labels as `key=value,key=value`, such as `env=prod`. |
| `--execution-count-store` | `<temp dir>/prometheus-command-time.json` | File that holds the run counter, see below.               |
| `--version`               |                                           | Print the version and exit.                               |
| `-h`, `--help`            |                                           | Print the help and exit.                                  |

### What it pushes

After the command ends, four metrics are pushed to
`<pushgateway-url>/metrics/job/<job-name>/instance/<instance-name>/<label>/<value>...`, one request
each:

| Metric                         | Type    | Value                                       |
| ------------------------------ | ------- | ------------------------------------------- |
| `job_duration_seconds`         | gauge   | Seconds the command took.                   |
| `job_exit_status`              | gauge   | The command's exit status, `0` for success. |
| `job_last_execution_timestamp` | gauge   | Unix time the command ended.                |
| `job_executions_total`         | counter | Runs counted in the local counter file.     |

Labels are `job`, `instance` and whatever you pass in `--labels`. Because the Pushgateway keeps
what it is given until someone deletes it, a job that runs once a day shows its last result all
day, and you can alert on `job_exit_status != 0` or on a stale `job_last_execution_timestamp`.

### Behaviour worth knowing

- **Exit status.** The wrapper exits with your command's status. A command that cannot be started
  (not found) gives `1`. A command killed by a signal is pushed as `-1` and the wrapper exits `255`.
- **Pushgateway down.** The command still runs and its output and exit status are unchanged. Each
  failed push prints an `Error:` line on stderr and the wrapper does not retry, so that run is
  simply missing from Prometheus. A non-2xx answer is reported the same way.
- **Duration.** The clock starts at the whole second the command began, so the value reads up to one
  second long (a command that exits at once can show `0.4`). Do not rely on it below a second.
- **Run counter.** `job_executions_total` is not read back from the Pushgateway. It counts runs in a
  JSON file in the temp directory, per Pushgateway URL, job, instance and labels, so it starts again
  at `1` whenever that file is gone: in a Kubernetes Job pod it is always `1`. Point
  `--execution-count-store` at a persistent path if you need a real count.
- **Instance.** The default is the hostname, which in Kubernetes is the pod name, so every pod
  becomes a new series in the Pushgateway. Set `--instance-name` to keep one series per job.
- **Labels.** A label without `=`, or a key that does not start with a letter or underscore, makes
  every push fail with an error. The command still runs.
- **Output.** The command's stdin, stdout and stderr pass straight through. The wrapper also prints
  its own log lines, starting with `[<timestamp>]:`, on stdout.

## In a Kubernetes Job

Because the image only downloads the binary, the Job uses an init container to fetch it into a
shared volume and mounts it into the container that runs the command. Replace `v<version>` with a
release tag that has files attached. The init container needs to reach GitHub. The container that
runs the command can be any image: the binary is static.

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: sleep
spec:
  ttlSecondsAfterFinished: 86400
  template:
    spec:
      restartPolicy: OnFailure
      initContainers:
        - name: install-prometheus-command-timer
          image: ghcr.io/meysam81/prometheus-command-timer:v<version>
          args: ["--directory", "/shared"]
          volumeMounts:
            - mountPath: /shared
              name: shared
      containers:
        - name: sleep
          image: busybox:1
          command:
            - prometheus-command-timer
            - --pushgateway-url=http://pushgateway.monitoring.svc.cluster.local:9091
            - --job-name=sleep
            - --instance-name=sleep
            - --
          args: ["sh", "-c", "sleep 10"]
          volumeMounts:
            - mountPath: /usr/local/bin/prometheus-command-timer
              name: shared
              subPath: prometheus-command-timer
      volumes:
        - name: shared
          emptyDir: {}
```

[`job.yml`](job.yml) in the repo is a close variant. The wrapper's exit status is the container's,
so `restartPolicy` and `backoffLimit` still see a failure.

## Verify a download

Binaries in a release are signed with [cosign](https://docs.sigstore.dev/cosign/system_config/installation/)
without a long-lived key: each has a `.sig` and a `.pem` next to it, and `checksums.txt` lists the
archive hashes.

```sh
tar xzf prometheus-command-timer-linux-amd64.tar.gz
sha256sum --ignore-missing -c checksums.txt
cosign verify-blob prometheus-command-timer \
  --signature prometheus-command-timer-linux-amd64.sig \
  --certificate prometheus-command-timer-linux-amd64.pem \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity-regexp '^https://github.com/meysam81/prometheus-command-timer/'
```

Release images are signed too. `latest` and the other CI builds are not.

```sh
cosign verify ghcr.io/meysam81/prometheus-command-timer:v<version> \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-identity https://github.com/meysam81/prometheus-command-timer/.github/workflows/ci.yml@refs/heads/main
```

## Contributing and security

Bug reports and fixes are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). Please report
vulnerabilities privately, as [SECURITY.md](SECURITY.md) describes.

## License

[Apache-2.0](LICENSE).

---

If prometheus-command-timer saved you from writing this wrapper yourself, a
[star](https://github.com/meysam81/prometheus-command-timer) helps other people find it.
