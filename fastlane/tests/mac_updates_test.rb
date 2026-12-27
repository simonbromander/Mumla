require "minitest/autorun"
require "tmpdir"
require_relative "../mac_updates"

class MacUpdatesTest < Minitest::Test
  def info
    { "CFBundleIdentifier" => "com.mumla.app", "MumlaDistribution" => "direct",
      "CFBundleVersion" => "33", "CFBundleShortVersionString" => "1.0.1",
      "SUFeedURL" => MumlaMacUpdates::FEED_URL, "SUPublicEDKey" => "test-key",
      "SURequireSignedFeed" => true, "SUVerifyUpdateBeforeExtraction" => true,
      "SUEnableAutomaticChecks" => false, "SUAutomaticallyUpdate" => false,
      "SUAllowsAutomaticUpdates" => false, "SUEnableSystemProfiling" => false }
  end

  def test_configuration_matches_app
    assert_equal "33", MumlaMacUpdates.validate_info!(info, "test-key")["CFBundleVersion"]
  end

  def test_wrong_identity_distribution_feed_or_key_rejected
    %w[CFBundleIdentifier MumlaDistribution SUFeedURL SUPublicEDKey].each do |field|
      assert_raises(MumlaMacUpdates::Error) { MumlaMacUpdates.validate_info!(info.merge(field => "wrong"), "test-key") }
    end
  end

  def test_security_checks_cannot_be_disabled
    %w[SURequireSignedFeed SUVerifyUpdateBeforeExtraction].each do |field|
      assert_raises(MumlaMacUpdates::Error) { MumlaMacUpdates.validate_info!(info.merge(field => false), "test-key") }
    end
  end

  def test_background_updates_and_profiling_cannot_be_enabled
    %w[SUEnableAutomaticChecks SUAutomaticallyUpdate SUAllowsAutomaticUpdates SUEnableSystemProfiling].each do |field|
      assert_raises(MumlaMacUpdates::Error) { MumlaMacUpdates.validate_info!(info.merge(field => true), "test-key") }
    end
  end

  def test_build_version_cannot_be_invalid
    ["0", "-1", "33 beta", ""].each do |build|
      assert_raises(MumlaMacUpdates::Error) { MumlaMacUpdates.validate_info!(info.merge("CFBundleVersion" => build), "test-key") }
    end
  end

  def test_private_or_credentialed_enclosures_are_rejected
    Dir.mktmpdir do |directory|
      path = File.join(directory, "feed.xml")
      ["http://github.com/example", "https://user:token@github.com/example", "https://github.com/simonbromander/Mumla/releases/download/example.zip"].each do |url|
        File.write(path, %(<rss xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle"><channel><item><sparkle:version>33</sparkle:version><enclosure url="#{url}" length="1" sparkle:edSignature="signed"/></item></channel></rss>))
        assert_raises(MumlaMacUpdates::Error) { MumlaMacUpdates.feed_items(path) }
      end
    end
  end

  def test_public_key_is_derived_from_exported_key_files
    Dir.mktmpdir do |directory|
      path = File.join(directory, "key")
      File.write(path, Base64.strict_encode64("s" * 64 + "p" * 32))
      assert_equal Base64.strict_encode64("p" * 32), MumlaMacUpdates.public_key(path)
      File.write(path, "not a key")
      assert_raises(MumlaMacUpdates::Error) { MumlaMacUpdates.public_key(path) }
      skip "This Ruby cannot derive Ed25519 keys" unless OpenSSL::PKey::PKey.method_defined?(:public_to_der)
      # RFC 8032, section 7.1, test 1.
      File.write(path, Base64.strict_encode64(["9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60"].pack("H*")) + "\n")
      expected = ["d75a980182b10ab7d54bfed3c964073a0ee172f3daa62325af021a68f707511a"].pack("H*")
      assert_equal Base64.strict_encode64(expected), MumlaMacUpdates.public_key(path)
    end
  end

  def test_key_file_replaces_the_keychain_account
    assert_equal ["--account", "com.mumla.app"], MumlaMacUpdates.key_arguments(nil)
    assert_equal ["--ed-key-file", "/tmp/key"], MumlaMacUpdates.key_arguments("/tmp/key")
  end
end
