#!/bin/bash
#Layer 4: main menu and database menu
echo "====================================================="
echo "=====You've successfully connected to ${db_name}!====="
echo "====================================================="

operation_choices=("Manipulate Table" "Manipulte Data" "Back to Main Menu")

echo "Which of the following operations would you like to perform?:"
select item in "${operation_choices[@]}"; do
  case $item in
    "${operation_choices[0]}")
      ls .
      read -p "Which of the tables would you like making changes to?: " table_name
      . "$MAIN_DIRECTORY"/lib/table_ops.sh
      ;;
    "${operation_choices[1]}")
      . "$MAIN_DIRECTORY"/lib/row_ops.sh
      ;;
    "${operation_choices[2]}")
      . "$MAIN_DIRECTORY"/dbms.bash
      break
      ;;
    *)
      echo "Invalid option! Please try again!"
      ;;
  esac
done
