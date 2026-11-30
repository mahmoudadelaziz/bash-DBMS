#!/bin/bash
#Layer 3: insert, select, delete, update
echo "====================================================="
echo "================Hello from Row Ops==================="
echo "====================================================="

manipualate_data() {
  read -p "Which table would you like to manipulate the data? " table_name
  echo "========== Manipulating data of Table ${table_name} =========="
}
