# どの環境でも使う GUI アプリ (cask)、Mac App Store アプリ (mas)、formula。
#
# **リストだけを宣言する** (split-public-core)。homebrew.enable と onActivation
# (更新や cleanup の方針) は利用側が決める。利用側が homebrew.enable を true に
# しなければ、ここのリストは何も導入しない。
#
# ここに置いたものは core を使うすべての環境に入り、利用側では外せない。
# 特定の環境でだけ使うアプリは、利用側が homebrew.casks / masApps に足す。
{ ... }:
{
  homebrew = {
    # Homebrew でしか導入できない formula。
    #   mas                  : masApps の導入に必要
    #   leaf-markdown-viewer : ターミナルの Markdown ビューア (コマンドは leaf)。
    #                          nixpkgs に無いため。nixpkgs に入ったら home.packages へ移す
    brews = [
      "mas"
      "leaf-markdown-viewer"
    ];

    # 公式でない tap。cask を素の名前で書くので、tap の側に trusted が要る
    # (Homebrew 6.0.0 以降、信頼していない tap の cask は黙ってスキップされる)。
    #   browseros-ai/tap : browseros-neo の配布元
    #   stablyai/orca    : orca の配布元
    taps = [
      {
        name = "browseros-ai/tap";
        trusted = true;
      }
      {
        name = "stablyai/orca";
        trusted = true;
      }
    ];

    # browseros-neo はエージェントが MCP で操作するブラウザ。MCP を話すどの
    # エージェントからも使えるので core に置く。MCP の登録と skill は
    # アプリの「Connect」が書くので、利用側は宣言しない (README の
    # 「エージェントの設定は利用側が持つ」)。
    # 公式の homebrew-cask の browseros は人が使う別のアプリ。
    #
    # orca は AI のコーディングエージェントを並べて動かす作業場所 (エージェントごとの
    # worktree とペイン、状態の表示、別の Mac で動く Orca への接続)。どのエージェントを
    # 並べるかによらず使うので core に置く。Orca の中で動かすエージェントの設定 (skill、
    # エージェントの設定) は利用側が持つ (README の「エージェントの設定は利用側が持つ」)。
    # - CLI (orca) は cask の binary が Homebrew の bin に置くものを使う。アプリの中の
    #   「CLI を入れる」は PATH の別の場所に宣言の外のファイルを置くので使わない。
    # - cask が auto_updates true なので、Orca は自分で更新する (onActivation.upgrade が
    #   false の利用側でも上がる)。宣言で版を固定しない。
    # - テレメトリは宣言で止めない。各 Mac で入れた後に最初の操作として Settings →
    #   Privacy でオフにする (README の「Orca」)。
    #
    # ghostty と 2 つのフォントは modules/common/ghostty.nix が前提にしている
    # (設定だけを生成し、本体とフォントはここで入れる)。1password は署名と ssh の
    # agent (git.nix / ssh.nix) が前提にしている。
    casks = [
      "1password"
      "1password-cli"
      "browseros-neo"
      "firefox"
      "font-sauce-code-pro-nerd-font"
      "font-source-han-code-jp"
      "ghostty"
      "google-chrome"
      "httpie-desktop"
      "obsidian"
      "stablyai/orca/orca"
      "visual-studio-code"
    ];

    masApps = {
      "Keynote" = 409183694;
      "Numbers" = 409203825;
      "Pages" = 409201541;
      "Xcode" = 497799835;
    };
  };
}
