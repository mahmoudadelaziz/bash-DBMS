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

menu_choices=("List Databases"
  "Create a Database"
  "Connect to a Database"
  "Drop a Database")

select item in "${menu_choices[@]}"; do
  case $item in
    "${menu_choices[0]}")
      # The logic for listing existing databases
      echo "Listing your databases:"
      ls -l | grep "\-db$"
      ;;
    "${menu_choices[1]}")
      # The logic for creating a database
      echo "Let's proceed to create your Database!"
      ;;
    "${menu_choices[2]}")
      # The logic for connecting to a database
      echo "Let's connect you to a Database!"
      echo "Which database would you like to connect to?"
      ;;
    "${menu_choices[3]}")
      # The logic for deleting a database
      echo "Which database would you like to delete"
      ;;
    *)
      # The logic for handling an invalid menu input
      echo "Invalid option! Please try again!"
      ;;
  esac

done
