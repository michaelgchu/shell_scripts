#!/usr/bin/env bash
SCRIPTNAME='Background Music CLI'
LAST_UPDATED='2026-12-27'
SCRIPT_AUTHOR="Michael G Chu, https://github.com/michaelgchu/ + LLM"
# A mostly vibe-coded script to provide a scheme for regularly listening to the same YouTube videos.
# Requires the ytlisten.bash script.

# -------------------------------
# "Constants", Globals / Defaults
# -------------------------------

# "Configuration File" Location - it's really just "bookmarks"
CONFIG_FILE="$HOME/.config/bgm.conf"

# --- Example Configuration File Structure ---
# The config file has a simple key=value format.
# Each line defines one music choice. For example:
# bestsongever=https://youtu.be/dQw4w9WgXcQ?si=3D7kqUaYXIf5Xhch


# -------------------------------
# Confirming helper script is available
# -------------------------------
if hash ytlisten.bash 2>/dev/null ; then
	HELPER='ytlisten.bash'
elif hash ytlisten 2>/dev/null ; then
	HELPER='ytlisten'
else
	echo "Error: the 'ytlisten.bash' script must exist within your \$PATH."
	echo "(It can also exist as 'ytlisten'.)"
	exit 1
fi


# -------------------------------
# Parsing the config (bookmarks) file
# -------------------------------
declare -A choices
if [[ ! -f "$CONFIG_FILE" ]]; then
	# "The script will run, but no saved entries will be available until you create it."
	echo "Note: Configuration file not found at $CONFIG_FILE."
else
	# --- Loading Choices from Config File ---
	while IFS='=' read -r key value; do
		# Skip comments (#) and empty lines
		if [[ "$key" =~ ^#.* ]] || [[ -z "$key" ]]; then
			continue
		fi
		# Trim whitespace from key and value
		key=$(echo "$key" | xargs)
		value=$(echo "$value" | xargs)
		# Ensure both key and value are present before adding to the array
		if [[ -n "$key" && -n "$value" ]]; then
			choices["$key"]="$value"
		fi
	done < "$CONFIG_FILE"
fi


# -------------------------------
# Helper Function to Save URL (only 1 spot, but simplifies that section)
# -------------------------------
save_to_config() {
	local title="$1"
	local url="$2"

	# Basic sanitization for the title (to ensure it's a valid key)
	# Replace spaces with underscores and ensure it's alphanumeric/underscore
	local safe_title=$(echo "$title" | tr ' ' '_' | tr -cd '[:alnum:]_')

	if [[ -z "$safe_title" ]]; then
		echo "Error: Invalid title provided. URL was not saved."
		return 1
	fi

	echo "$safe_title=$url" >> "$CONFIG_FILE"
	echo "Success: '$title' has been saved to $CONFIG_FILE."
}


# -------------------------------
# Main Line
# -------------------------------

cat << EOM
=========================================
BGM Player Interface
=========================================

Select an option:
  [M] Menu: Choose from saved entries.
  [U] URL: Enter a direct http(s):// URL.
  [Q] Quit.

EOM
read -p 'Enter choice (M/U/Q): ' mode_choice

case "$mode_choice" in

	M|m)
		# --- Mode M: Menu Selection ---
		if [ ${#choices[@]} -eq 0 ]; then
			echo "No saved entries found in $CONFIG_FILE. You can add one using the 'U' option."
		else
			echo -e "\n--- Available Saved Entries ---"
			# Print available options (keys)
			echo "Available options: ${!choices[@]}"
			read -p 'Enter the name of the entry to listen to: ' response
			if [[ -v choices["$response"] ]]; then
				echo "Calling helper. NOTE: on WSL2, expect stream to break if you lock your computer!"
				$HELPER "${choices[$response]}"
			else
				echo "Error: '$response' is not a valid saved entry."
			fi
		fi
		;;

	U|u)
		# --- Mode U: Direct URL Input ---
		read -p "Enter the full URL (e.g., https://...): " url_input

		# Basic URL validation (checks for http/https prefix)
		if [[ "$url_input" =~ ^https?:// ]]; then
			echo "Calling helper with direct URL. NOTE: on WSL2, expect stream to break if you lock your computer!"
			$HELPER "$url_input"

			# Prompt to Save (After playing a direct URL)
			read -p "Do you want to save this URL as a new favourite? (y/n): " save_prompt
			if [[ "$save_prompt" =~ ^[Yy]$ ]]; then
				read -p "Enter a title/name for this URL: " new_title
				if [[ -n "$new_title" ]]; then
					save_to_config "$new_title" "$url_input"
				fi
			fi
		else
			echo "Error: Invalid URL format. Please ensure it starts with http:// or https://."
		fi
		;;

	Q|q)
		echo "Exiting BGM Player. Goodbye!"
		exit 0
		;;
	*)
		echo "Invalid mode selected. Please choose M, U, or Q."
		;;
esac

#EOF
