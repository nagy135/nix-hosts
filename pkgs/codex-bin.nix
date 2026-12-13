{
  lib,
  stdenvNoCC,
  fetchurl,
  installShellFiles,
  versionCheckHook,
}:
stdenvNoCC.mkDerivation rec {
  pname = "codex";
  version = "0.177.3";

  src = fetchurl {
    url = "https://registry.npmjs.org/@openai/codex/-/codex-${version}-linux-arm64.tgz";
    hash = "sha512-UKpOueFYuSQzb9g004tLHgrGbTTBSQ9NVU5AOLxI+urQkaXayKKrEUj5SJtnmdmm8ADSboSICNIT3EUplwoXPA==";
  };

  nativeBuildInputs = [installShellFiles];
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    # Keep the helpers and runtime resources relative to the CLI.
    mkdir -p "$out"
    cp -r vendor/aarch64-unknown-linux-musl/. "$out/"
    installShellCompletion --cmd codex \
      --bash <("$out/bin/codex" completion bash) \
      --fish <("$out/bin/codex" completion fish) \
      --zsh <("$out/bin/codex" completion zsh)
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [versionCheckHook];

  meta = {
    description = "OpenAI Codex CLI, official ARM64 release";
    homepage = "https://github.com/openai/codex";
    license = lib.licenses.asl20;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    platforms = ["aarch64-linux"];
    mainProgram = "codex";
  };
}
