require "minitest/autorun"
require "tmpdir"
require_relative "../lib/release_build"

class ReleaseBuildTest < Minitest::Test
  ROOT = File.expand_path("../..", __dir__)

  class FakeRelease < ReleaseBuild
    attr_accessor :branch, :dirty, :untracked, :fail_commit
    attr_reader :commands

    def initialize(root)
      super
      @branch = "u/jimmyho/codex/testflight"
      @dirty = @untracked = ""
      @commands = []
    end

    def git(*args)
      @commands << args
      case args.first
      when "branch" then @branch
      when "status" then @dirty
      when "ls-files" then @untracked
      when "rev-parse" then "a" * 40
      when "diff" then PROJECT_FILE
      when "commit"
        raise "Commit failed" if @fail_commit
        "committed"
      else raise "Unexpected git call #{args.inspect}"
      end
    end

    def verify_secrets!; end
  end

  def setup
    FileUtils.mkdir_p(File.join(ROOT, "tmp"))
    @root = Dir.mktmpdir("release-test-", File.join(ROOT, "tmp"))
    FileUtils.mkdir_p(File.join(@root, ReleaseBuild::PROJECT))
    @path = File.join(@root, ReleaseBuild::PROJECT_FILE)
    @original = File.read(File.join(ROOT, ReleaseBuild::PROJECT_FILE))
    File.write(@path, @original)
    @release = FakeRelease.new(@root)
    @events = []
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def run_beta(upload: nil, archive: nil)
    @release.beta(
      latest: lambda { |version| @events << [:latest, version]; 40 },
      archive: archive || lambda { |output| @events << [:archive, output]; "artifact.ipa" },
      upload: upload || lambda { |ipa| @events << [:upload, ipa] }
    )
  end

  def record
    JSON.parse(File.read(Dir[File.join(@root, "tmp/releases/*/release.json")].fetch(0)))
  end

  def test_success_only_changes_build_tokens_and_commits_after_upload
    run_beta
    assert_equal @original.sub(/"CURRENT_PROJECT_VERSION": "\d+",/, %("CURRENT_PROJECT_VERSION": "41",)), File.read(@path)
    assert_equal [:latest, :archive, :upload], @events.map(&:first)
    assert_equal @release.version, @events.first.last
    assert_equal "committed", record["status"]
    commit = @release.commands.find { |command| command.first == "commit" }
    assert_equal ["--", ReleaseBuild::PROJECT_FILE], commit.last(2)
    assert_includes commit, "--only"
    message = File.read(commit[commit.index("-F") + 1])
    assert_includes message, "Source-commit: #{'a' * 40}"
    assert_operator message.lines.first.strip.length, :<=, 72
  end

  def test_reads_the_app_marketing_version_from_the_project
    assert_equal @original[/"MARKETING_VERSION": "([\d.]+)",/, 1], @release.version
  end

  def test_rejects_per_configuration_versions_and_a_missing_app_target
    File.write(@path, @original.sub('"MARKETING_VERSION":', %("MARKETING_VERSION[config=Release]": "9.9",\n        "MARKETING_VERSION":)))
    assert_raises(RuntimeError) { @release.version }
    File.write(@path, @original.sub('"CURRENT_PROJECT_VERSION":', %("CURRENT_PROJECT_VERSION[config=Release]": "9",\n        "CURRENT_PROJECT_VERSION":)))
    assert_raises(RuntimeError) { @release.set_build_number(41) }
    File.write(@path, @original.gsub(%("#{ReleaseBuild::IDENTIFIER}",), '"com.example.other",'))
    assert_raises(RuntimeError) { @release.version }
  end

  def test_upload_failure_preserves_bump_and_uncertain_record_without_commit
    assert_raises(RuntimeError) { run_beta(upload: ->(_) { raise "Transport failed" }) }
    assert_equal "upload_started", record["status"]
    assert_includes File.read(@path), %("CURRENT_PROJECT_VERSION": "41",)
    refute @release.commands.any? { |args| args.first == "commit" }
  end

  def test_archive_failure_never_uploads_or_commits
    assert_raises(RuntimeError) { run_beta(archive: ->(_) { raise "Archive failed" }) }
    assert_equal "archiving", record["status"]
    refute @events.any? { |event| event.first == :upload }
    refute @release.commands.any? { |args| args.first == "commit" }
  end

  def test_commit_failure_records_successful_upload
    @release.fail_commit = true
    assert_raises(RuntimeError) { run_beta }
    assert_equal "uploaded", record["status"]
  end

  def test_rejects_main_detached_dirty_and_untracked_source
    ["main", ""].each do |branch|
      @release.branch = branch
      assert_raises(RuntimeError) { run_beta }
    end
    @release.branch = "release"
    @release.dirty = " M source.swift"
    assert_raises(RuntimeError) { run_beta }
    @release.dirty = ""
    @release.untracked = "checklists/checklists/New.swift"
    assert_raises(RuntimeError) { run_beta }
    assert_empty @events
    assert_equal @original, File.read(@path)
  end

  def test_allows_untracked_codex_configuration
    @release.untracked = ".codex/hooks.json"
    run_beta
    assert_equal "committed", record["status"]
  end

  def test_real_git_records_upload_when_build_number_is_already_current
    release = ReleaseBuild.new(@root)
    def release.verify_secrets!; end
    release.git("init", "-b", "release-test")
    release.git("config", "user.name", "Release test")
    release.git("config", "user.email", "release-test@example.invalid")
    release.git("config", "commit.gpgsign", "false")
    File.write(File.join(@root, ".gitignore"), "tmp/\n")
    release.git("add", ".gitignore", ReleaseBuild::PROJECT_FILE)
    message = File.join(@root, "tmp", "initial-message.txt")
    FileUtils.mkdir_p(File.dirname(message))
    File.write(message, "Prepared test fixture.\n")
    release.git("commit", "-F", message)
    original_sha = release.git("rev-parse", "HEAD")
    current = @original[/"CURRENT_PROJECT_VERSION": "(\d+)",/, 1].to_i
    path = release.beta(latest: ->(_) { current - 1 }, archive: ->(_) { "artifact.ipa" }, upload: ->(_) {})
    refute_equal original_sha, release.git("rev-parse", "HEAD")
    assert_equal "", release.git("diff", "HEAD^", "HEAD", "--", ReleaseBuild::PROJECT_FILE)
    assert_includes release.git("log", "-1", "--format=%B"), "Source-commit: #{original_sha}"
    assert_equal "committed", JSON.parse(File.read(path))["status"]
  end

  def test_archive_validation_archives_into_its_own_folder_without_git
    outputs = []
    @release.archive_only(archive: ->(output) { outputs << output; "artifact.ipa" })
    assert_equal [File.join(@root, "tmp/archive-validation")], outputs
    assert_empty @release.commands
    assert_equal @original, File.read(@path)
  end

  class XcodebuildRecorder < ReleaseBuild
    attr_reader :runs
    attr_accessor :fail_stage, :write_ipa

    def initialize(root)
      super
      @runs = []
      @write_ipa = true
    end

    def verify_secrets!; end

    def xcodebuild!(stage, log, *args)
      @runs << [stage, log, args]
      raise "xcodebuild #{stage} failed" if stage == @fail_stage
      return unless stage == "export" && @write_ipa

      File.write(File.join(args[args.index("-exportPath") + 1], "checklists.ipa"), "")
    end
  end

  def test_archive_and_export_signs_automatically_and_returns_the_ipa
    release = XcodebuildRecorder.new(@root)
    output = File.join(@root, "out")
    assert_equal File.join(output, "checklists.ipa"), release.archive_and_export(output)
    assert_equal %w[archive export], release.runs.map(&:first)
    archive = release.runs[0][2]
    assert_equal %w[clean archive], archive.first(2)
    assert_includes archive, "-allowProvisioningUpdates"
    assert_includes archive, "CODE_SIGN_STYLE=Automatic"
    assert_equal "Release", archive[archive.index("-configuration") + 1]
    export = release.runs[1][2]
    assert_includes export, "-allowProvisioningUpdates"
    assert_equal archive[archive.index("-archivePath") + 1], export[export.index("-archivePath") + 1]
    plist = File.read(export[export.index("-exportOptionsPlist") + 1])
    assert_includes plist, "<key>method</key><string>app-store-connect</string>"
    assert_includes plist, "<key>manageAppVersionAndBuildNumber</key><false/>"
  end

  def test_archive_failure_skips_export
    release = XcodebuildRecorder.new(@root)
    release.fail_stage = "archive"
    assert_raises(RuntimeError) { release.archive_and_export(File.join(@root, "out")) }
    assert_equal %w[archive], release.runs.map(&:first)
  end

  def test_export_without_ipa_fails
    release = XcodebuildRecorder.new(@root)
    release.write_ipa = false
    error = assert_raises(RuntimeError) { release.archive_and_export(File.join(@root, "out")) }
    assert_match(/wrote no/, error.message)
  end

  def test_previous_ipa_does_not_pass_for_a_failed_export
    release = XcodebuildRecorder.new(@root)
    release.write_ipa = false
    output = File.join(@root, "out")
    FileUtils.mkdir_p(output)
    File.write(File.join(output, "checklists.ipa"), "stale")
    assert_raises(RuntimeError) { release.archive_and_export(output) }
  end

  def test_archive_only_runs_archive_and_export_by_default
    release = XcodebuildRecorder.new(@root)
    assert_equal File.join(@root, "tmp/archive-validation/checklists.ipa"), release.archive_only
    assert_equal %w[archive export], release.runs.map(&:first)
  end

  def test_xcodebuild_failure_names_the_log_and_its_errors
    bin = File.join(@root, "bin")
    FileUtils.mkdir_p(bin)
    fake = File.join(bin, "xcodebuild")
    File.write(fake, "#!/bin/sh\necho 'note: building'\necho 'x.swift:1: error: boom'\nprintf '\\377\\n'\nexit 65\n")
    File.chmod(0o755, fake)
    log = File.join(@root, "archive.log")
    previous = ENV["PATH"]
    ENV["PATH"] = "#{bin}:#{previous}"
    error = assert_raises(RuntimeError) { ReleaseBuild.new(@root).xcodebuild!("archive", log, "archive") }
    assert_includes error.message, log
    assert_includes error.message, "error: boom"
    refute_includes error.message, "note: building"
  ensure
    ENV["PATH"] = previous
  end

  def test_source_change_during_archive_stops_before_upload
    assert_raises(RuntimeError) do
      run_beta(archive: lambda { |_|
        File.write(@path, File.read(@path) + "// changed\n")
        "artifact.ipa"
      })
    end
    refute @events.any? { |event| event.first == :upload }
  end

  def test_release_secret_bypass_rejected
    previous = ENV["SKIP_RELEASE_SECRETS_CHECK"]
    ENV["SKIP_RELEASE_SECRETS_CHECK"] = "1"
    assert_raises(RuntimeError) { ReleaseBuild.new(@root).verify_secrets! }
  ensure
    ENV["SKIP_RELEASE_SECRETS_CHECK"] = previous
  end
end
