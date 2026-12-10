# ssh クライアントの設定 (~/.ssh/config)。
#
# 以前は ssh/config と ssh/config.d/*.conf の生ファイルを out-of-store symlink で
# 置き、Include で読ませていた。宣言から生成する形に変えたので
# (retire-out-of-store-symlinks)、config.d と Include は無くなり、
# ~/.ssh/config 1 枚が store のコピーとして置かれる。
#
# **ブロックの順序に意味がある。** ssh は同じキーワードの**最初の値**を採るので、
# ホスト個別の値は `Host *` より前になければならない (github.com の
# ControlMaster no と `Host *` の ControlMaster auto)。settings."*" は
# home-manager が必ず最後に出力する (defaultHostBlock を並べ替えの後ろに付ける)。
# それ以外のブロックは DAG の順 (指定の無いものは属性名の昇順) に出る。重なるキーワードを
# 持つのは github.com のファイルの鍵の Match と 1Password の Match (どちらも IdentityAgent)
# だけで、その順は DAG で明示している (下の githubKeyFile)。
{ config, lib, ... }:
let
  cfg = config.dotfiles;
  onePasswordPaths = import ./one-password.nix;
  unattended = import ./unattended-key.nix lib cfg.git.unattendedSigningKey;
in
{
  programs.ssh = {
    enable = true;

    # **既定値を引き継がない。** 既定 (true) では home.manager が settings."*" に
    # ForwardAgent no / AddKeysToAgent no / Compression no / ServerAliveInterval 0 /
    # HashKnownHosts no / UserKnownHostsFile ~/.ssh/known_hosts / ControlMaster no …
    # を注入し、さらに「将来削除される」旨の警告を毎回出す。移行前の ssh/config は
    # これらを 1 つも設定していない。とくに UserKnownHostsFile は ssh 組み込みの
    # 既定 (~/.ssh/known_hosts と ~/.ssh/known_hosts2 の 2 つ) を置き換えてしまう。
    enableDefaultConfig = false;

    # package の既定は null。openssh は入れず、macOS 同梱のものを使う (従来どおり)。

    settings = {
      # --- ホストごとの設定 ---
      #
      # 接続先は利用側が programs.ssh.settings.<host> に書く (split-public-core)。
      # 利用側のブロックも、下の規則のとおり属性名の昇順で `Host *` より前に出る。
      #
      # Host 行に書いた名前 (ワイルドカードを含まないもの) は zsh の補完
      # (_ssh_hosts) の候補になる。_ssh_hosts は ~/.ssh/config を読むが
      # known_hosts は読まない。

      "github.com" = {
        User = "git";
        # 多重化しない。`Host *` の ControlMaster auto より前に出る必要がある。
        ControlMaster = "no";
      };

      # --- 全ホスト共通 (旧 10-canonicalize.conf + 90-general.conf) ---
      #
      # 2 つの `Host *` ブロックを 1 つにまとめた。重なるキーワードが無いので
      # ssh から見た実効値は変わらない (ssh -G で確認済み)。
      "*" = {
        CanonicalizeHostname = true;
        CanonicalizeFallbackLocal = true;

        PreferredAuthentications = "publickey";
        ControlMaster = "auto";
        ControlPath = "~/.ssh/%C.sock";
        ControlPersist = "10s";
      };
    }
    # --- 1Password の SSH agent (旧 95-1password.conf) ---
    #
    # 以前はファイル名の文字列一致で配置を出し分けていた (files.nix の
    # onePasswordConf と、それを守る assertions)。option で直接分岐できるように
    # なったので、どちらも要らなくなった。
    // lib.optionalAttrs cfg.onePassword.enable {
      # 1Password の SSH agent を認証に使う。macOS 固有のパスを含むため、
      # 1Password を動かすホストにのみ出力する。
      # 同じ agent が git の署名にも使われる (modules/common/git.nix の署名ラッパーと、
      # 署名鍵を名前で選ぶ keyCommand)。ソケットのパスは one-password.nix にある。
      #
      # ssh 越しのシェルでは適用しない (remote-agent-forwarding)。IdentityAgent は
      # SSH_AUTH_SOCK を上書きするため、無条件に置くと転送された agent が使われず、
      # 承認が接続先の画面に出て止まる。SSH_CONNECTION があり、転送ソケットが実在する
      # とき (ssh 越しのシェル) は適用しないので、ssh は既定どおり SSH_AUTH_SOCK
      # (転送された agent) を使う。
      # 条件は git.nix の isForwarded (署名ラッパーと鍵を選ぶ keyCommand が共有) とそろえる。
      #
      # - ソケットの実在も見るのは、ssh 越しのシェルから起動して長く残るプロセス (nohup した
      #   もの、ssh 越しに起動したアプリ) が、切断の後も古い SSH_CONNECTION を持つため。
      #   sshd は切断時にソケットを消すので、無ければ 1Password に戻す。
      # - 公式の例は SSH_TTY で判定するが、TTY なしの実行 (ssh host 'git ...') では
      #   空になり誤判定する。
      # - $SSH_CONNECTION は引用符で囲む。Match exec は $SHELL (未設定なら /bin/sh)
      #   で実行され、sh / bash では空白区切りの値が分割されて [ がエラーを出す。
      #
      # header に書くのは、条件が属性名にできないため (引用符とバックスラッシュを含む)。
      onePassword = {
        header = ''Match host * exec "[ ! -S \"$SSH_AUTH_SOCK\" ] || [ -z \"$SSH_CONNECTION\" ]"'';
        # 値に空白を含むので、生成される行でも引用符で囲む必要がある。
        IdentityAgent = ''"~/${onePasswordPaths.agentSocket}"'';
      };
    }
    # --- github.com へのファイルの鍵 (orca-ready-core) ---
    // lib.optionalAttrs (cfg.git.unattendedSigningKey != null) {
      # 利用側が dotfiles.git.unattendedSigningKey で与えた鍵のファイル (秘密鍵と .pub) が
      # 両方ある Mac では、github.com への ssh の認証にその鍵だけを使う。署名と同じ判定
      # (unattended-key.nix。git.nix の署名のラッパーと keyCommand も同じものを埋め込む) で、
      # ssh 越しかどうかは見ない (鍵のファイルが先)。鍵のファイルを置いた Mac では、手の操作も
      # ssh 越しのシェルも、承認なしに push する。github.com 以外の接続先には使わない。
      #
      # - IdentitiesOnly と IdentityAgent none で agent を使わない。agent (1Password、
      #   転送されたもの) の鍵が先に出ると、承認で止まる。
      # - 1Password の Match より前に置く。ssh は同じキーワードの最初の値を採るので、
      #   この IdentityAgent none が 1Password の IdentityAgent に勝つ。順は属性名の並びに
      #   頼らず DAG で明示する。
      # - option が null なら、このブロックを作らない。
      githubKeyFile = lib.hm.dag.entryBefore [ "onePassword" ] {
        header = unattended.sshMatchHeader;
        IdentityFile = unattended.sshIdentityFile;
        IdentitiesOnly = true;
        IdentityAgent = "none";
      };
    };
  };
}
