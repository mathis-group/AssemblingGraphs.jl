#!/bin/bash

# Directory containing the files
directory="../graph_data/"

# Executable to run
executable="./assembly"

# Maximum allowed time in seconds before killing the executable
timeout_duration=1.0

# Log file to record outputs
log_file="execution_log.txt"

# Clear the log file at the start
> "$log_file"

# Loop through each file in the directory
for file in "$directory"/*
do
    echo "Processing $file" >> "$log_file"
    
    # Use 'timeout' to run the executable with a time limit
    /usr/bin/timeout "--signal=SIGINT" "$timeout_duration" "$executable" "-molfile=false" "-file=$file" >> "$log_file" 2>&1
    
    # Check if the executable was killed due to timeout
    if [ $? -eq 124 ]; then
        echo "Execution of $executable was killed after $timeout_duration seconds for file $file" >> "$log_file"
    fi
done

echo "All files processed." >> "$log_file"
