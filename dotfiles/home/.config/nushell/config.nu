#?###################
#?# INFORMATIONAL ###
#?###################

# * Author: Melvin Quick
# * Last Modified: 2026-10-27

# * Notes
# * -----
# * This config is best viewed with the Better Comments extension by Aaron Bond in VS Code
# * This config relies on certain tools being installed on the system
# * Tool List: AM, Awk, Bandit, Bat, Caligula, Curl, Docker, Flatpak, Grep, Head, Hostnamectl, Pacman, Python, Sed, Starship, Uname, UV, Yay

#?#####################
#?# DEFAULT EDITORS ###
#?#####################

$env.config.buffer_editor = "code"
$env.EDITOR = "micro"

#?###########################
#?# REMOVE WELCOME BANNER ###
#?###########################

$env.config.show_banner = false

#?###############
#?# FUNCTIONS ###
#?###############

def bandit_check [] {
    bandit -c bandit.yaml -r .
}

def burn_arch_iso [] {
    cd ~/Downloads
    download_arch_iso
    print "Starting Caligula to burn the Arch Linux ISO to a USB drive...\n"
    caligula burn archlinux-x86_64.iso
    print "\nArch Linux ISO has been burned to the USB drive successfully!"
}

def clear_package_cache [] {
    sudo find /var/cache/pacman/pkg -maxdepth 1 -name 'download-*' -exec rm -rf '{}' +
}

def delete_unused_dependencies [] {
    sudo pacman -Rns ...(pacman -Qdtq | lines)
}

def docker_upgrade [] {
    let dirs: list<string> = ls | where type == dir | get name

    for $dir in $dirs {
        cd ~/docker/($dir)

        docker compose pull out+err> /dev/null
        docker compose down out+err> /dev/null
        docker compose up -d out+err> /dev/null
        docker image prune -af out+err> /dev/null

        if $dir == "nextcloud" {
            sleep 10sec
            docker compose exec -u www-data app php occ upgrade out+err> /dev/null
            docker compose exec -u www-data app php occ db:add-missing-indices out+err> /dev/null
            docker compose exec -u www-data app php occ maintenance:repair --include-expensive out+err> /dev/null
            docker compose exec -u www-data app php occ maintenance:mode --off out+err> /dev/null
            ./ssl_restart_script.sh out+err> /dev/null
        }

        print $"Container ($dir) has been upgraded successfully!"
    }
}

def download_arch_iso [] {
    let path: string = $"($env.HOME)/Downloads/archlinux-x86_64.iso"
    print "Downloading the Arch Linux ISO from the MIT mirror..."
    try { curl https://mirrors.mit.edu/archlinux/iso/latest/archlinux-x86_64.iso --output $path --silent} catch { |e|
        print $"Error downloading Arch Linux ISO: ($e.msg)"
        return
    }
    print $"Arch Linux ISO has been downloaded successfully to ($path)"
}

def handy_encoder [
    --input (-i): string = "" # Give the path to the file you want to encode
    --output (-o): string = "" # Give the path to the output directory you want to place the file in
    ] {
        let $in_path: string = $input

        if ($input == "") {
            print "You need to provide an input file path! e.g., handy_encoder --input /path/to/input/file"
            return
        }

        let $filename: string = ($in_path | path basename)
        let $filename_no_ext: string = ($filename | str replace --regex '\.[^.]+$' '')
        let $out_path: string = if ($output == "") {$env.PWD | path join $"($filename_no_ext).mkv" | path expand} else {$output | path join $"($filename_no_ext).mkv" | path expand}
        let $preset_file: string = $"($nu.default-config-dir)/HandyMKV.json"

        HandBrakeCLI --preset-import-file $preset_file --input $in_path --output $out_path
}

def list_database_errors [] {
    print "-------------------"
    print "| DATABASE ERRORS |"
    print "-------------------"
    pacman -Dk
    print "\n"
}

def list_foreign_packages [] {
    print "--------------------"
    print "| FOREIGN PACKAGES |"
    print "--------------------"
    if (try { pacman -Qm } | is-empty) {
        print "No foreign packages found!"
        } else {
            pacman -Qm
        }
    print "\nBe sure to keep on top of any packages in this output for security reasons! Always read the PKGBUILD!"
    print "\n"
}

def os_install_age [] {
    let install_date: string = head -n 1 /var/log/pacman.log | awk '{print substr($1,2,10)}'
    let install_date_datetime: any = $install_date | into datetime
    let today: any = date now | format date "%Y-%m-%d" | into datetime
    
    let os_install_age: int = ($today - $install_date_datetime) / 1day | math floor

    print $"OS Install Date: ($install_date)"
    print $"OS Age: ($os_install_age) Days"
}

def package_count [] {
    print "------------------"
    print "| PACKAGE COUNTS |"
    print "------------------"
    let system_packages: int = pacman -Qn | wc -l | str trim | into int
    let system_packages_aur: int = pacman -Qm | wc -l | str trim | into int
    let flatpaks: int = flatpak list | wc -l | str trim | into int
    let appimages: int = am -f | grep -oP 'INSTALLED \K\d+' | str trim | into int
    let total_packages: int = [$system_packages, $system_packages_aur, $flatpaks, $appimages] | math sum
    print $"System Packages: ($system_packages)"
    print $"AUR Packages: ($system_packages_aur)"
    print $"Flatpaks: ($flatpaks)"
    print $"AppImages: ($appimages)"
    print $"Total Packages: ($total_packages)"
}

def reboot_pending_check [
    --verbose (-v) # Display the Active and Current Kernel information currently in use
] {
    print "----------------"
    print "| REBOOT CHECK |"
    print "----------------"
    let active_kernel: string = uname | get kernel-release | sed 's/\./-/g'
    let current_kernel: string = pacman -Qs kernel | grep "local/linux " | awk '{print $2}' | sed 's/\./-/g'

    if $active_kernel != $current_kernel {
        print "REBOOT REQUIRED"
    } else {
        print "REBOOT NOT REQUIRED"
    }

    if $verbose {
        print $"Active Kernel: ($active_kernel)"
        print $"Current Kernel: ($current_kernel)"
    }
}

def reflector [] {
    print "Updating the mirrorlist with the 5 best mirrors in the US by download rate..."
    try {sudo reflector --latest 5 --country us --sort rate --save /etc/pacman.d/mirrorlist} catch { |e|
        print $"Error updating mirrorlist: ($e.msg)"
        return
    }
    print "Mirrorlist updated successfully!\n"
    let see_mirrors: string = input "Would you like to see the updated mirrorlist? (y/n): "
    if $see_mirrors == "y" {
        print ""
        cat /etc/pacman.d/mirrorlist
    } else {
        print "\nYou can view the updated mirrorlist later by running: mirrorlist"
    }
}

def search_installed_programs [
    --keyword (-k): string = "" # Pass a keyword to search your installed applications for
    ] {
    if $keyword == "" {
        print "You need to provide a keyword to search for! e.g., search_installed_programs --keyword nushell"
    } else {
        let pacman_matches: string = (try {yay -Qs $keyword | grep -e core/ -e extra/ -e community/ -e multilib/ -e testing/ -e staging/ -e local/ -e aur/} catch {""})
        let flatpak_matches: string = (try {flatpak list | grep -i $keyword | awk '{print "flathub/" $1}'} catch {""})
        let am_matches: string = (try {am -f $keyword | lines | where $it =~ '^\s*◆' | where $it =~ $keyword | each { |line| $"am/(($line | str replace --regex '^\s*◆\s*' '' | split row ' : ' | first | str trim))" } | to text | awk '{print $1}'} catch {""})

        let keyword_matches: string = ([$pacman_matches, $flatpak_matches, $am_matches] | str join "\n" | str trim)

        if ($keyword_matches | is-empty) {
            print $"No programs found on the system containing the keyword '($keyword)'"
        } else {
            print $keyword_matches
        }
    }
}

def search_repo_programs [
    --keyword (-k): string = "" # Pass a keyword to search the remote repositories for
    ] {
    if $keyword == "" {
        print "You need to provide a keyword to search for! e.g., search_repo_programs --keyword nushell"
    } else {
        let pacman_matches: string = (try {yay -Ss $keyword | grep -e core/ -e extra/ -e community/ -e multilib/ -e testing/ -e staging/ -e local/ -e aur/} catch {""})
        let flatpak_matches: string = (try {flatpak search $keyword | awk -F'\t' '{print $NF "/" $1, $4}'} catch {""})
        let am_matches: string = (try {am -q $keyword | lines | where $it =~ '^\s*◆' | each { |line| $"am/(($line | str replace --regex '^\s*◆\s*' '' | split row ' : ' | first | str trim))" } | to text} catch {""})
        
        let keyword_matches: string = ([$pacman_matches, $flatpak_matches, $am_matches] | str join "\n" | str trim)

        if ($keyword_matches | is-empty) {
            print $"No programs found in the Standard Repositories, Chaotic AUR, AUR, or Flathub containing the keyword '($keyword)'"
        } else {
            print $keyword_matches
        }
    }
}

def upgrade_appimages [] {
    print "--------------------"
    print "| APPIMAGE UPDATES |"
    print "--------------------"
    am -u
    am -c
    print "\n"
}

def upgrade_apps [] {
    print "------------------"
    print "| PACMAN UPDATES |"
    print "------------------"
    sudo pacman -Syu --noconfirm
    sudo pacman -Sc --noconfirm
    print "\n"
}

def upgrade_apps_aur [] {
    print "---------------"
    print "| YAY UPDATES |"
    print "---------------"
    yay -Syua --noconfirm
    yay -Sc --noconfirm
    print "\n"
}

def upgrade_flatpaks [] {
    print "-------------------"
    print "| FLATPAK UPDATES |"
    print "-------------------"
    flatpak update --assumeyes
    flatpak uninstall --unused --assumeyes
    print "\n"
}

def upgrade_system [] {
    clear_package_cache
    upgrade_apps
    clear_package_cache
    upgrade_apps_aur
    clear_package_cache
    upgrade_flatpaks
    upgrade_appimages
    list_foreign_packages
    list_database_errors
    reboot_pending_check
}

def upgrade_uv_project_dependencies [] {
    print "--------------------------------"
    print "| BUMPING PROJECT DEPENDENCIES |"
    print "--------------------------------"
    uvbump --root . --upgrade

    print "\n"
    
    print "--------------------------------"
    print "| SYNCING PROJECT DEPENDENCIES |"
    print "--------------------------------"
    uv sync --upgrade --all-groups

    print "\n"
}

def weather [
    --city (-c): string = "" # Search for weather in this city
    --state (-s): string = "" # Search for weather in this state
    ] {
    if ($city == "") or ($state == "") {
        print "You need to provide the City AND State arguments! e.g., weather --city Philadelphia --state Pennsylvania"
    } else {
        http get $"https://wttr.in/($city)+($state)+USA?format=%0A+Location:+($city),+($state)+%0A+Forecast:+%c+%0A+Rainfall:+%p+%0A+Temp:+%t\(%f\)+%0A+Moon:+%m+%0A"
    }
}

#?#############
#?# ALIASES ###
#?#############

alias cat = bat --color=always
alias pyver = python --version
alias reboot = sudo reboot now
alias shutdown = sudo shutdown now
alias cpc = clear_package_cache
alias dockup = docker_upgrade
alias rpc = reboot_pending_check
alias upgrade = upgrade_system
alias fzb = fuzzy_bat
alias sip = search_installed_programs
alias srp = search_repo_programs
alias pc = package_count
alias hostname = sudo hostnamectl
alias uvup = upgrade_uv_project_dependencies
alias osage = os_install_age
alias dud = delete_unused_dependencies
alias lfp = list_foreign_packages
alias lde = list_database_errors
alias motd = cat /etc/motd --plain
alias mirrorlist = cat /etc/pacman.d/mirrorlist

#?##############
#?# STARSHIP ###
#?##############

mkdir ($nu.data-dir | path join "vendor/autoload")
starship init nu | save -f ($nu.data-dir | path join "vendor/autoload/starship.nu")