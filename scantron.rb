class Scantron < Formula
  desc "Universal code scanner - grep on steroids for DevOps engineers"
  homepage "https://github.com/GriffinCanCode/scantron"
  version "0.1.0"
  
  if OS.mac?
    if Hardware::CPU.arm?
      url "https://github.com/GriffinCanCode/scantron/releases/download/v#{version}/scantron-v#{version}-aarch64-apple-darwin.tar.gz"
      sha256 "REPLACE_WITH_ACTUAL_SHA256_FOR_ARM64_MAC"
    else
      url "https://github.com/GriffinCanCode/scantron/releases/download/v#{version}/scantron-v#{version}-x86_64-apple-darwin.tar.gz"
      sha256 "REPLACE_WITH_ACTUAL_SHA256_FOR_X86_64_MAC"
    end
  elsif OS.linux?
    if Hardware::CPU.arm?
      url "https://github.com/GriffinCanCode/scantron/releases/download/v#{version}/scantron-v#{version}-aarch64-unknown-linux-gnu.tar.gz"
      sha256 "REPLACE_WITH_ACTUAL_SHA256_FOR_ARM64_LINUX"
    else
      url "https://github.com/GriffinCanCode/scantron/releases/download/v#{version}/scantron-v#{version}-x86_64-unknown-linux-gnu.tar.gz"
      sha256 "REPLACE_WITH_ACTUAL_SHA256_FOR_X86_64_LINUX"
    end
  end

  def install
    bin.install "scantron"
  end

  test do
    system "#{bin}/scantron", "--version"
    system "#{bin}/scantron", "--help"
  end
end
