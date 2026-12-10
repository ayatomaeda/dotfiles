# 鍵のファイル (dotfiles.git.unattendedSigningKey) の場所と、鍵のファイルが揃っているかの
# 判定を組む (orca-ready-core)。
#
# **モジュールではない。** lib と option の値 (ホームからの相対パス) を受け取って文字列の
# 集合を返すだけの関数で、default.nix の imports に入れない。git.nix (署名のラッパーと
# 鍵を選ぶ keyCommand) と ssh.nix (github.com の Match) が `import ./unattended-key.nix` で読む。
# 3 か所が同じ判定を埋め込むので、判定と場所の組み方はここ 1 か所にだけ書く。判定がずれると、
# keyCommand が返す公開鍵、signProgram が署名する鍵、github.com への ssh の鍵が食い違う。
#
# option が null のときは、使う側がこの関数の結果を参照しない (遅延評価なので何も組まれない)。
lib: path:
let
  # 鍵の場所を "$HOME/…" で組む。git は keyCommand をシェルを通さずに実行するので
  # (git.nix の keyCommand の注記)、$HOME はスクリプトの中で展開する。ssh の Match exec も
  # $SHELL で実行されるので、同じ行を使う。
  shellAssign = ''unattended_key="$HOME/"${lib.escapeShellArg path}'';

  # 秘密鍵と .pub の両方があるか。ssh 越しかどうかは見ない (鍵のファイルが先)。
  ready = ''[ -f "$unattended_key" ] && [ -f "$unattended_key.pub" ]'';

  # ssh の設定の二重引用符の中に置くための変換。ssh は引用符の中の \" と \\ を戻し、
  # Match exec と IdentityFile の % を展開する (%% が % に戻る)。
  sshQuote = s: lib.replaceStrings [ "\\" "\"" "%" ] [ "\\\\" "\\\"" "%%" ] s;
in
{
  inherit shellAssign ready;

  # ssh.nix の github.com の Match の header。$SHELL (sh / bash を含む) で実行されるので、
  # 変数は引用符で囲んである (ready)。
  sshMatchHeader = ''Match host github.com exec "${sshQuote "${shellAssign}; ${ready}"}"'';

  # ssh の IdentityFile の値。ssh は ~ をアカウントのホームに展開する。
  sshIdentityFile = ''"~/${sshQuote path}"'';
}
