const fs = require('node:fs')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { createHash } = require('node:crypto')

function render(archive, version, repo) {
  if (!/^\d+\.\d+(?:\.\d+)?$/.test(version)) throw Error('Invalid app version')
  if (repo && !/^[A-Za-z0-9][A-Za-z0-9-]*\/[A-Za-z0-9_][A-Za-z0-9_.-]*$/.test(repo))
    throw Error('Expected GitHub owner/repository')
  const zip = fs.readFileSync(archive)
  if (zip.readUInt32LE(0) !== 0x04034b50) throw Error('Expected a ZIP file')
  const sha = createHash('sha256').update(zip).digest('hex')
  const homepage = repo ? 'https://github.com/' + repo : 'https://www.albertolinde.com/'
  const url = repo ? homepage + '/releases/download/v#{version}/ProfileFlow-macOS.zip'
                   : pathToFileURL(archive).href
  return `cask "profileflow" do
  version "${version}"
  sha256 "${sha}"

  url "${url}"
  name "ProfileFlow"
  desc "Route web links to browser profiles"
  homepage "${homepage}"

  depends_on macos: :sonoma

  app "ProfileFlow.app"

  uninstall quit: "com.albertolinde.ProfileFlow"
end
`
}
module.exports = render
if (require.main === module) {
  const [version, repo] = process.argv.slice(2)
  process.stdout.write(render(path.resolve(__dirname, '../ProfileFlow-macOS.zip'), version, repo))
}
