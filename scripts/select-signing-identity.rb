# frozen_string_literal: true

require "open3"
require "openssl"

name = ARGV.fetch(0)
identity_list, identity_status = Open3.capture2(
  "/usr/bin/security", "find-identity", "-v", "-p", "codesigning"
)
abort "Could not read code-signing identities" unless identity_status.success?

fingerprints = identity_list.lines.grep(/"#{Regexp.escape(name)}"/).map do |line|
  line[/\b[0-9A-F]{40}\b/]
end.compact

certificates, certificate_status = Open3.capture2(
  "/usr/bin/security", "find-certificate", "-a", "-c", name, "-p"
)
abort "Could not read certificates for #{name}" unless certificate_status.success?

matches = certificates.scan(/-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----/m).map do |pem|
  certificate = OpenSSL::X509::Certificate.new(pem)
  fingerprint = OpenSSL::Digest::SHA1.hexdigest(certificate.to_der).upcase
  [certificate.not_after, fingerprint] if fingerprints.include?(fingerprint)
end.compact

newest = matches.max_by(&:first)
abort "No valid signing identity found for #{name}" unless newest

puts newest.last
