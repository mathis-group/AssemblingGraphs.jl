import numpy as np
import random

# Define the grid world
grid = [
    [0, 0, 0, 1],
    [0, -1, 0, -1],
    [0, 0, 0, 0]
]

# Define actions
actions = ['up', 'right', 'down', 'left']

# Initialize Q-table
q_table = np.zeros((len(grid), len(grid[0]), len(actions)))

# Hyperparameters
alpha = 0.1  # Learning rate
gamma = 0.9  # Discount factor
epsilon = 0.1  # Exploration rate

# Function to choose an action
def choose_action(state):
    if random.uniform(0, 1) < epsilon:
        return random.choice(actions)
    else:
        return actions[np.argmax(q_table[state])]

# Function to get next state
def get_next_state(state, action):
    row, col = state
    if action == 'up' and row > 0:
        row -= 1
    elif action == 'right' and col < len(grid[0]) - 1:
        col += 1
    elif action == 'down' and row < len(grid) - 1:
        row += 1
    elif action == 'left' and col > 0:
        col -= 1
    return (row, col)

# Training loop
episodes = 1000
for _ in range(episodes):
    state = (2, 0)  # Start position
    while state != (0, 3):  # Goal state
        action = choose_action(state)
        next_state = get_next_state(state, action)
        reward = grid[next_state[0]][next_state[1]]
        
        old_q = q_table[state + (actions.index(action),)]
        next_max = np.max(q_table[next_state])
        
        new_q = (1 - alpha) * old_q + alpha * (reward + gamma * next_max)
        q_table[state + (actions.index(action),)] = new_q
        
        state = next_state

# Function to find the optimal path
def get_optimal_path():
    state = (2, 3)#(2, 3)
    path = [state]
    while state != (0, 3):
        action = actions[np.argmax(q_table[state])]
        state = get_next_state(state, action)
        path.append(state)
    return path

# Print the optimal path
print("Optimal path:", get_optimal_path())
# print(q_table)
print(np.transpose(q_table,(2,0,1)))