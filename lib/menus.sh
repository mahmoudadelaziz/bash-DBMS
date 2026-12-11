#!/bin/bash
#Layer 4: main menu and database menu

source "$MAIN_DIRECTORY"/lib/table_ops.sh
source "$MAIN_DIRECTORY"/lib/row_ops.sh

echo "====================================================="
# shellcheck disable=SC2154 # db_name is assigned in the dbms.bash
echo "====You've successfully connected to ${db_name}!====="
echo "====================================================="

operation_choices=("Create Table" "Manipulate Table" "Manipulte Data" "List Tables" "Back to Main Menu")

# If the DB has no tables yet, start by creating one
current_table_count=$(ls . | wc -l)
if [ "$current_table_count" -eq 0 ]; then
  # If new DB, start creating tables
  echo "Let's proceed to set up your Database."
  create_table
fi

# Table operations
echo "Which of the following operations would you like to perform?"
# Modify the select menu prompt
old_PS3="$PS3"
PS3="#(DB-Connected:${db_name}) >> "
select item in "${operation_choices[@]}"; do
  case $item in
    "${operation_choices[0]}")
      create_table
      echo "Going back to Main Menu..."
      echo
      ;;
    "${operation_choices[1]}")
      manipulate_table
      echo "Going back to Main Menu..."
      echo
      ;;
    "${operation_choices[2]}")
      manipulate_data
      echo "Going back to Main Menu..."
      echo
      ;;
    "${operation_choices[3]}")
      # List table names
      echo "${db_name} has the following tables:"
      list_tables
      echo "Going back to Main Menu..."
      echo
      ;;
    "${operation_choices[4]}")
      echo "Going back to Main Menu..."
      echo
      break
      ;;
    *)
      echo "Invalid option! Please try again!"
      ;;
  esac
  REPLY="" # empty REPLY makes the outer select reprint its menu
done

cd "$MAIN_DIRECTORY" || exit 1 # Go back to Main Directory
PS3="$old_PS3"                 # Reset the inner prompt
REPLY=""
