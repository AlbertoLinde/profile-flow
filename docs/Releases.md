# Releasing ProfileFlow

The [build workflow](https://github.com/AlbertoLinde/profile-flow/actions/workflows/build.yml) uses standard GitHub-hosted runners and the built-in job token. It needs no personal access token or paid signing credentials. macOS uses an ad hoc signature and the Windows executable is unsigned.

## Rehearse

Select **Run workflow** on the main branch and enter a numeric version such as `1.2.0`. The rehearsal builds the actual packages, verifies the embedded version numbers, tests the Mac installation and checks the archives. Download the **release-assets** artifact to inspect both ZIPs and **SHA256SUMS.txt**. Manual runs never publish.

## Publish

Start from an up-to-date main branch with passing checks. Choose an unused version higher than the last release. A tag push publishes publicly.

```sh
git switch main
git pull --ff-only
git tag v1.2.0
git push origin v1.2.0
```

Replace the example version in both commands. Tags must be numeric, with two or three components, and point to a commit on the history of main. The tag supplies the release version to Xcode and the Windows compiler. Ordinary source builds use the project defaults.

After both clients pass, CI checks the archive contents, the Cask digest and the SHA-256 manifest. The publish job creates a draft with generated notes, uploads both ZIPs and the manifest, then publishes the release. Existing releases are never overwritten. If an upload is interrupted, inspect the draft assets and logs before retrying. Do not reuse a published version.

## Homebrew

The [tap workflow](https://github.com/AlbertoLinde/homebrew-tap/actions/workflows/sync.yml) checks hourly for new stable releases. The initial 1.1 preview is the only prerelease exception. For an immediate check, run the workflow manually or use the following command.

```sh
gh workflow run sync.yml --repo AlbertoLinde/homebrew-tap
```

The tap verifies the archive against the GitHub asset digest and the checksum manifest. It updates only the version and checksum in its own Cask, then tests a fresh install and uninstall on macOS. If the scheduled workflow becomes inactive, [re-enable it in Actions](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/disable-and-enable-workflows) and run it once.

To confirm the installed version on a Mac, run `brew list --cask --versions profileflow`. Homebrew distribution does not notarize the application.
