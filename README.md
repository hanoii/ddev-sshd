[![tests](https://github.com/hanoii/ddev-sshd/actions/workflows/tests.yml/badge.svg?branch=main)](https://github.com/hanoii/ddev-sshd/actions/workflows/tests.yml)
![project is maintained](https://img.shields.io/maintenance/yes/2026.svg)

# ddev-sshd <!-- omit in toc -->

<!-- toc -->

- [What is ddev-sshd?](#what-is-ddev-sshd)
- [Installation](#installation)
- [Usage](#usage)
- [Known issues](#known-issues)
- [Install the dev version](#install-the-dev-version)

<!-- tocstop -->

## What is ddev-sshd?

This adds an ssh server to the web container. If `ddev auth ssh` has previously
been run, it will export your local keys as authorized keys so you can ssh into
the container.

If you run `ddev auth ssh` after the project has started, run `ddev sshd:keys`
to add the keys.

The exposed host port will change on each restart, you can look for it on
`ddev describe`.

## Installation

```sh
ddev add-on get hanoii/ddev-sshd
ddev restart
```

## Usage

This add-on comes with a `ddev sshd:config` command that modifies your local ssh
configuration so that you can `ssh <project>.ddev.site` (the project's first
hostname). An ssh session starts in the project root, with the web container's
environment variables, much like `ddev ssh`. Those are loaded inside the
container when the session starts, so they never end up in your `~/.ssh`.

It writes the project's settings to `~/.ssh/config.ddev.d/<project>`, and adds
`Include "config.ddev.d/*"` at the top of your `~/.ssh/config` if it is not
there yet. If you remove `#ddev-generated` from the project's file, it is not
overwritten anymore.

As the port changes on each restart, the command has to run again after each
start. You can test it, and if you are happy with what it does, you can add it
to a post-start hook in your project's `.ddev/config.yaml`:

```yaml
hooks:
  post-start:
    - exec-host: ddev sshd:config
```

If you are curious about what the command will add, try

```sh
ddev sshd:config --dry-run
```

## Known issues

`ddev start` on a project that is already running warns
`Unable to start web_extra_daemons`
([ddev/ddev#9233](https://github.com/ddev/ddev/issues/9233)). The add-on starts
the ssh server itself in a post-start hook, so the warning can be ignored.

## Install the dev version

You can always install the latest code:

```sh
ddev add-on get https://github.com/hanoii/ddev-sshd/tarball/main
```

**Contributed and maintained by [@hanoii](https://github.com/hanoii)**
