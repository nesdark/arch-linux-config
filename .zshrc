# Oh My Zsh
export ZSH="$HOME/.oh-my-zsh"
export ZSH_CUSTOM="$ZSH/custom"
ZSH_THEME="agnoster"
plugins=(git zsh-autosuggestions zsh-syntax-highlighting zoxide)
source $ZSH/oh-my-zsh.sh

# PATH additions (local tools, scripts, pyenv)
export PATH="$HOME/.local/bin:$HOME/scripts:$HOME/bin:$PATH"
export PATH="$HOME/.pyenv/bin:$PATH"
if command -v pyenv >/dev/null 2>&1; then
  eval "$(pyenv init -)"
  eval "$(pyenv virtualenv-init -)"
fi

# nvm (installed under ~/.config/nvm)
export NVM_DIR="$HOME/.config/nvm"
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"

if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

if command -v fastfetch >/dev/null 2>&1; then
  [[ $- == *i* ]] && fastfetch
fi

alias ollama-serve='OLLAMA_MODELS="/mnt/programming-projects/ollama-models" ollama serve'
alias work="dev-session main"
alias personal="dev-session personal"
alias cheatsheet="kitty +kitten less ~/Notes/terminal-cheatsheet.md"
savepc() { save-dotfiles "$@"; }
if [ -f /usr/share/fzf/key-bindings.zsh ]; then
  source /usr/share/fzf/key-bindings.zsh
fi
if [ -f /usr/share/fzf/completion.zsh ]; then
  source /usr/share/fzf/completion.zsh
fi

# Optional: keep powerlevel10k settings if you re-enable that theme.
# [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
