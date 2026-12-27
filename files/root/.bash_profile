# .bash_profile

# Get the aliases and functions
if [ -f ~/.bashrc ]; then
	. ~/.bashrc
fi

# User specific environment and startup programs

PATH=$PATH:$HOME/bin

export PATH

# Clear the login prompt /etc/profile leaves above the banner.
if [ -t 1 ]; then
	clear
	[ -f /etc/banner ] && cat /etc/banner
fi
