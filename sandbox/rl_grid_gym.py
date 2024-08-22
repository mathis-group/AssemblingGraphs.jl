import gymnasium as gym
import numpy as np
import random
from gymnasium import spaces

class CustomEnv(gym.Env):
    def __init__(self):
        super(CustomEnv, self).__init__()
        
        self.grid = [
            [0, 0, 0, 1],
            [0, -1, 0, -1],
            [0, 0, 0, 0]
        ]
        self.action_space = spaces.Discrete(4)  # up, right, down, left
        self.observation_space = spaces.Discrete(12)  # 3x4 grid
        self.start_pos = (2, 0)
        self.current_pos = self.start_pos
        
    def step(self, action):
        row, col = self.current_pos
        if action == 0 and row > 0:  # up
            row -= 1
        elif action == 1 and col < 3:  # right
            col += 1
        elif action == 2 and row < 2:  # down
            row += 1
        elif action == 3 and col > 0:  # left
            col -= 1
        
        self.current_pos = (row, col)
        reward = self.grid[row][col]
        done = (row == 0 and col == 3)
        return self.current_pos, reward, done, False, {}
    
    def reset(self, seed=None):
        super().reset(seed=seed)
        self.current_pos = self.start_pos
        return self.current_pos, {}

# Create the environment
env = CustomEnv()

# Initialize Q-table
q_table = np.zeros([env.observation_space.n, env.action_space.n])

# Hyperparameters
alpha = 0.1
gamma = 0.9
epsilon = 0.1

# Training the agent
episodes = 1000

for _ in range(episodes):
    state, _ = env.reset()
    done = False
    
    while not done:
        if random.uniform(0, 1) < epsilon:
            action = env.action_space.sample()  # Explore
        else:
            action = np.argmax(q_table[state])  # Exploit
        
        next_state, reward, done, _, _ = env.step(action)
        
        old_value = q_table[state, action]
        next_max = np.max(q_table[next_state])
        
        new_value = (1 - alpha) * old_value + alpha * (reward + gamma * next_max)
        q_table[state, action] = new_value
        
        state = next_state

# Function to get optimal path
def get_optimal_path(env, q_table):
    state, _ = env.reset()
    path = [state]
    done = False
    
    while not done:
        action = np.argmax(q_table[state])
        state, _, done, _, _ = env.step(action)
        path.append(state)
    
    return path

# Print the optimal path
optimal_path = get_optimal_path(env, q_table)
print("Optimal path:", optimal_path)