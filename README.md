# setup-caravan

A GitHub Action that installs [Caravan](https://github.com/miyagawa/caravan), the Perl project and dependency manager, on Linux and macOS runners and caches its builds between runs.

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: miyagawa/setup-caravan@v1
  - run: caravan install --frozen && caravan exec prove -lr t
```

The action:

- Downloads the Caravan release for the runner (Linux x86_64 and aarch64, macOS arm64 and x86_64) and checks its SHA-256 against the release's `SHA256SUMS`, or against the `checksum` input if you set one.
- Resolves `latest` through the GitHub API, using the job's token to avoid the rate limit for anonymous requests.
- Installs the binary into the runner's tool cache, adds it to `PATH`, and sets the version and path as outputs.
- Optionally sets up a perl: the one on `PATH` or one that Caravan downloads.
- Caches Caravan's builds (`~/.caravan/builds`) and downloads (`~/.caravan/cache`), keyed on `cpanfile.snapshot`, the perl and the OS. If you set `CARAVAN_HOME` or `CARAVAN_CACHE_DIR`, it caches those directories instead.

## Inputs

| Input | Default | Description |
|---|---|---|
| `version` | `latest` | A Caravan release, such as `1.0.0`, or `latest`. |
| `checksum` | | The expected SHA-256 of this runner's release archive (`caravan-<target>.tar.gz`). Without it, the archive is checked against the release's `SHA256SUMS`. |
| `github-token` | `${{ github.token }}` | Token for the GitHub API requests that resolve `latest` and, with `perl-version`, list the perls Caravan can download. |
| `perl-version` | | The perl Caravan uses: `system` for the perl on `PATH`, or a version such as `5.42` that `caravan perl install` downloads. Empty leaves the choice to Caravan. See [Perl](#perl). |
| `working-directory` | `.` | The project directory, where `.perl-version` is looked up. |
| `cache` | `true` | Whether to cache Caravan's builds and downloads. |
| `cache-dependency-path` | `**/cpanfile.snapshot` | The files hashed into the cache key. Takes a glob, or one glob per line. |
| `cache-suffix` | | Text added to the end of the cache key. |

## Outputs

| Output | Description |
|---|---|
| `caravan-version` | The installed version, such as `1.0.0`. |
| `caravan-path` | The path to the `caravan` binary. |
| `perl-path` | The perl Caravan will use, when the action can tell. |
| `cache-hit` | `true` if the cache was restored from an exact key match. |

## Perl

Caravan picks a project's perl from `CARAVAN_PERL`, then `.perl-version`, then the perl on `PATH`. If the `.perl-version` file contains a version that isn't installed, `caravan install` downloads it from [relocatable-perl](https://github.com/skaji/relocatable-perl). There are three ways to set this up in CI.

**Let Caravan choose** (no `perl-version`). It uses your `.perl-version`, downloading it if needed, or the runner's perl. To download a perl, `caravan install` asks GitHub's API for the list of relocatable-perl releases. Shared runners often hit the limit for anonymous requests, so give Caravan the job's token:

```yaml
- run: caravan install --frozen
  env:
    CARAVAN_GITHUB_TOKEN: ${{ github.token }}
```

**Have Caravan download a perl:**

```yaml
- uses: miyagawa/setup-caravan@v1
  with:
    perl-version: "5.42"
```

This runs `caravan perl install 5.42`, sets `CARAVAN_PERL` to that perl and puts it first on `PATH`. relocatable-perl builds are available for Linux and macOS on x86_64 and arm64. Some releases aren't built: if the version you ask for isn't one of them, the step fails, so use the next setup instead.

**Use [actions-setup-perl](https://github.com/shogo82148/actions-setup-perl)'s perl.** It offers any perl version, and Windows:

```yaml
- uses: shogo82148/actions-setup-perl@v1
  with:
    perl-version: "5.42.3"
- uses: miyagawa/setup-caravan@v1
  with:
    perl-version: system
```

`system` sets `CARAVAN_PERL=system`, so Caravan uses the perl on `PATH` even when `.perl-version` names a version relocatable-perl doesn't ship. Caravan 1.0.1 and later use the perl on `PATH` without this when its version is exactly a full version pin such as `5.42.3`. A short pin such as `5.42` uses an installed 5.42 or downloads the newest relocatable-perl 5.42 build. Use `system` when you want the perl on `PATH` to serve a pin it doesn't match exactly, or on Caravan 1.0.0, to serve a full pin that relocatable-perl doesn't build.

## Caching

With `cache: true` the action restores and saves, through [actions/cache](https://github.com/actions/cache):

- `$CARAVAN_HOME/builds`, the built distributions, shared by every project on the same perl.
- `$CARAVAN_CACHE_DIR` (`$CARAVAN_HOME/cache` by default), the downloaded archives and the CPAN index.

The key is `setup-caravan-1-<os>-<arch>-perl<version>-<archname>-<hash>`. The hash covers the files that `cache-dependency-path` matches. When the snapshot changes, the newest cache for the same OS, architecture and perl is restored. `caravan install` reuses the builds that still match and builds the rest. The build directory is keyed by perl version and archname, so an older cache never mixes builds from another perl into yours.

The cache is saved when the job finishes. GitHub evicts caches that go unused for 7 days. A project with several snapshots can list them all:

```yaml
- uses: miyagawa/setup-caravan@v1
  with:
    cache-dependency-path: |
      cpanfile.snapshot
      xt/cpanfile.snapshot
```

If the repository doesn't commit `cpanfile.snapshot`, as a CPAN module that tests against the newest releases might not, no file matches and the key never changes. The cache is then saved once and never updated. Hash the cpanfile instead, so the cache is saved again when the cpanfile changes:

```yaml
- uses: miyagawa/setup-caravan@v1
  with:
    cache-dependency-path: cpanfile
```

Until the cpanfile changes, each run rebuilds the dependency releases that came out after the cache was saved.

## Pinning

`version: latest` follows new Caravan releases. To pin one and check the archive against a digest you recorded yourself:

```yaml
- uses: miyagawa/setup-caravan@v1
  with:
    version: 1.0.0
    checksum: 3d4f7857aeff49a948ae9c5687bb973c5b3e0bb8a38ca3dcea7bb0cfd010947f  # caravan-x86_64-unknown-linux-musl.tar.gz
```

A `checksum` covers one archive, so set it only in jobs that run on one OS and architecture. The digests are in each release's `SHA256SUMS`.

## Windows

Caravan doesn't publish a Windows release yet, so on a Windows runner the action fails with an error that says so. Run Caravan jobs on Linux or macOS runners for now.

## License

Licensed under either of the [MIT License](LICENSE-MIT) or the [Apache License, Version 2.0](LICENSE-APACHE), at your option.
