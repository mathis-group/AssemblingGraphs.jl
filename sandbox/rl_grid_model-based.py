import numpy as np
from collections import defaultdict

class GridWorldEnv:
    def __init__(self, size=4):
        self.size = size
        self.state = (0, 0)
        self.goal = (size-1, size-1)
        self.actions = ['up', 'right', 'down', 'left']

    def reset(self):
        self.state = (0, 0)
        return self.state

    def step(self, action):
        row, col = self.state
        if action == 'up' and row > 0:
            row -= 1
        elif action == 'right' and col < self.size - 1:
            col += 1
        elif action == 'down' and row < self.size - 1:
            row += 1
        elif action == 'left' and col > 0:
            col -= 1

        self.state = (row, col)
        reward = 10 if self.state == self.goal else -1  # Changed reward structure
        done = self.state == self.goal
        return self.state, reward, done

class ImprovedModelBasedAgent:
    def __init__(self, env):
        self.env = env
        self.model = defaultdict(lambda: defaultdict(lambda: {'next_state': None, 'reward': 0, 'count': 0}))
        self.value_table = defaultdict(float)
        self.gamma = 0.9
        self.epsilon = 0.1

    def update_model(self, state, action, next_state, reward):
        self.model[state][action]['next_state'] = next_state
        self.model[state][action]['reward'] = reward  # Direct assignment instead of accumulation
        self.model[state][action]['count'] += 1

    def value_iteration(self, iterations=100):
        for _ in range(iterations):
            delta = 0
            for state in self.model:
                if state == self.env.goal:
                    continue
                old_value = self.value_table[state]
                self.value_table[state] = max(
                    [self.model[state][action]['reward'] + 
                     self.gamma * self.value_table[self.model[state][action]['next_state']]
                     for action in self.model[state] if self.model[state][action]['next_state'] is not None],
                    default=0
                )
                delta = max(delta, abs(old_value - self.value_table[state]))
            if delta < 1e-6:
                break

    def choose_action(self, state, explore=True):
        if explore and np.random.random() < self.epsilon:
            return np.random.choice(self.env.actions)
        else:
            return max(self.env.actions,
                       key=lambda a: self.model[state][a]['reward'] + 
                                     self.gamma * self.value_table[self.model[state][a]['next_state']]
                       if self.model[state][a]['next_state'] is not None else -np.inf)

def train(env, agent, episodes=1000):
    for episode in range(episodes):
        state = env.reset()
        done = False

        while not done:
            action = agent.choose_action(state)
            next_state, reward, done = env.step(action)
            agent.update_model(state, action, next_state, reward)
            state = next_state

        agent.value_iteration()  # Perform value iteration after each episode

        if episode % 100 == 0:
            print(f"Episode {episode} completed")

    print("Training completed.")

# Run the improved model-based RL
env = GridWorldEnv()
agent = ImprovedModelBasedAgent(env)
train(env, agent)

# Test the trained agent
state = env.reset()
done = False
path = [state]
total_reward = 0

while not done:
    action = agent.choose_action(state, explore=False)
    state, reward, done = env.step(action)
    path.append(state)
    total_reward += reward

print("Optimal path found:", path)
print("Total reward:", total_reward)

# Print the value table
for i in range(env.size):
    for j in range(env.size):
        print(f"{agent.value_table[(i, j)]:.2f}", end="\t")
        print(i,j, end="\t")
    print()