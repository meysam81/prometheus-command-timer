# Contributing

Thanks for looking. prometheus-command-timer is a small project with one maintainer, so a little
coordination saves both of us time.

- **Bugs:** open an issue with what you did, what you expected and what happened. A fix is welcome
  as a pull request.
- **Features:** open an issue first. Not every idea fits, and it is better to find out before you
  write the code.
- **Security:** never in a public issue. See [SECURITY.md](SECURITY.md).

## Run it locally

You need Go and Docker. The module is a single `main` package plus `counter/`.

```sh
docker run -d --name pushgateway -p 9091:9091 prom/pushgateway
go build -o prometheus-command-timer .
./prometheus-command-timer --pushgateway-url http://localhost:9091 --job-name dev -- sleep 1
curl -s localhost:9091/metrics | grep '^job_'
docker rm -f pushgateway
```

## Pull requests

- Keep a pull request to one change, with tests for what it changes.
- Run `go vet ./...` and `go test ./...` before you push.
- Write commit messages as [Conventional Commits](https://www.conventionalcommits.org)
  (`fix: ...`, `feat: ...`): the changelog and releases come from them through release-please.

## License

By contributing you agree that your contribution is licensed under the
[Apache License 2.0](LICENSE), the license of this project.
