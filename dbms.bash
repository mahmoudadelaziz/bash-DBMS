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

menu_choices=("List Databases"
  "Create a Database"
  "Connect to a Database"
  "Drop a Database", "Exit")

select item in "${menu_choices[@]}"; do
  case $item in
    "${menu_choices[0]}")
      # The logic for listing existing databases
      echo "Listing your databases:"
      ls | grep "\-db$"
      ;;
    "${menu_choices[1]}")
      # The logic for creating a database
      echo "Let's proceed to create your Database!"
      . "$MAIN_DIRECTORY"/lib/menus.sh
      ;;
    "${menu_choices[2]}")
      # The logic for connecting to a database
      echo "Let's connect you to a Database!"
      ls | grep "\-db$"
      read -p "Which database would you like to connect to?: " db_name
      cd "$MAIN_DIRECTORY"/"$db_name"
      . "$MAIN_DIRECTORY"/lib/menus.sh
      break
      ;;
    "${menu_choices[3]}")
      # The logic for deleting a database
      echo "Which database would you like to delete"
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
