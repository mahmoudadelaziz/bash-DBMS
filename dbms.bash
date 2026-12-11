#!/usr/bin/bash
# Description: The entry point of our DBMS application
# This is the script that shows the main menu, from which
# the user can select how they wish to proceed.

# Author: Nour Ashour, Mahmoud Aziz
# Date Modified: Nov 28, 2026
echo "====================================================="
echo "============= Welcome to our Bash DBMS! ============="
echo "====================================================="
echo

MAIN_DIRECTORY=$(pwd)

# shellcheck disable=SC2054
menu_choices=("List Databases"
  "Create a Database"
  "Connect to a Database"
  "Drop a Database" "Exit")

select item in "${menu_choices[@]}"; do
  case $item in
    "${menu_choices[0]}")
      # The logic for listing existing databases
      echo "Listing your databases:"
      compgen -G "./*-db" >/dev/null && ls -d ./*-db | sed 's|^\./|> |' || echo "No databases available. Create one by choosing (2)."
      ;;
    "${menu_choices[1]}")
      # The logic for creating a database
      echo "Let's proceed to create your Database!"
      read -p "Please enter the Database name: " db_name
      mkdir "$MAIN_DIRECTORY"/"${db_name}-db"
      cd "$MAIN_DIRECTORY"/"${db_name}-db"
      . "$MAIN_DIRECTORY"/lib/menus.sh # Replace with DB-Connect-sequence
      ;;
    "${menu_choices[2]}")
      # The logic for connecting to a database
      echo "Let's connect you to a Database!"
      ls -d ./*-db | tr " " "\n" | tr "./" "> "
      read -p "Which database would you like to connect to?: " db_name
      while [ ! -d "$db_name" ]; do
        echo "This database does not exist."
        read -p "Please enter a valid name!" db_name
      done
      cd "$MAIN_DIRECTORY"/"$db_name"
      . "$MAIN_DIRECTORY"/lib/menus.sh
      ;;
    "${menu_choices[3]}")
      # The logic for deleting a database
      ls -d ./*-db | tr " " "\n" | tr "./" "> "
      read -p "Which database would you like to delete? " db_to_delete
      read -p "This CANNOT be undone. Are you absolutely sure (Y/N)? " decision
      if [ "$decision" = "Y" -o "$decision" = "y" ]; then
        rm -r "$db_to_delete"
        echo "Success! Deleted the database $db_to_delete."
        echo "Returning to Main Menu."
      fi
      ;;
    "${menu_choices[4]}")
      echo "Goodbye."
      break
      ;;
    *)
      # The logic for handling an invalid menu input
      echo "Invalid option! Please try again!"
      ;;
  esac

done
