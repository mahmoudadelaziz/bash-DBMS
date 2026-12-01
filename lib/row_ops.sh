#!/bin/bash
#Layer 3: insert, select, delete, update
echo "====================================================="
echo "================Hello from Row Ops==================="
echo "====================================================="

manipualate_data() {
  read -p "Which table would you like to manipulate the data? " table_name
  echo "========== Manipulating data of Table ${table_name} =========="
}
#!/bin/bash
#Layer 3: insert, select, delete, update
echo "====================================================="
echo "================Hello from Row Ops==================="
echo "====================================================="

manipualate_data() {
  read -p "Which table would you like to manipulate the data? " table_name
  echo "========== Manipulating data of Table ${table_name} =========="
}

insert_data() {
  ls ".data$"
  read -p "Which table would you like to enter data into?" table_name

  # LOOP TO ENTER DATA
  # FAIL EARLY WHEN INVALID INPUT IS GIVEN
  # EXIT LOOP WHEN DATA ENTRY IS COMPLETE
}
