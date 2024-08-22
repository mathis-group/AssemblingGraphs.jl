import numpy as np
import random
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
        reward = 1 if self.state == self.goal else 0
        done = self.state == self.goal
        return self.state, reward, done

class ModelBasedAgent:
    def __init__(self, env):
        self.env = env
        self.model = defaultdict(lambda: defaultdict(lambda: {'next_state': None, 'reward': 0, 'count': 0}))
        self.value_table = defaultdict(float)
        self.gamma = 0.9
        self.epsilon = 0.1

    def update_model(self, state, action, next_state, reward):
        self.model[state][action]['next_state'] = next_state
        self.model[state][action]['reward'] += reward
        self.model[state][action]['count'] += 1

    def plan(self, iterations=50):
        for _ in range(iterations):
            state = random.choice(list(self.model.keys()))
            action = random.choice(list(self.model[state].keys()))
            next_state = self.model[state][action]['next_state']
            if self.model[state][action]['reward'] != 0:
                avg_reward = self.model[state][action]['reward'] / self.model[state][action]['count']
            else:
                avg_reward = 0
            
            if next_state is not None:
                self.value_table[state] = max(self.value_table[state],
                                              avg_reward + self.gamma * self.value_table[next_state])

    def choose_action(self, state):
        if random.random() < self.epsilon:
            return random.choice(self.env.actions)
        else:
            return max(self.env.actions,
                       key=lambda a: self.model[state][a]['reward'] / self.model[state][a]['count']
                                     + self.gamma * self.value_table[self.model[state][a]['next_state']]
                       if self.model[state][a]['count'] > 0 and self.model[state][a]['next_state'] is not None
                       else 0)

def train(env, agent, episodes=1000):
    for episode in range(episodes):
        state = env.reset()
        done = False
        total_reward = 0

        while not done:
            action = agent.choose_action(state)
            next_state, reward, done = env.step(action)
            agent.update_model(state, action, next_state, reward)
            state = next_state
            total_reward += reward

        agent.plan()  # Perform planning after each episode

        if episode % 100 == 0:
            print(f"Episode {episode}, Total Reward: {total_reward}")

    print("Training completed.")

# Run the model-based RL
env = GridWorldEnv()
agent = ModelBasedAgent(env)
train(env, agent)

# Test the trained agent
state = env.reset()
done = False
path = [state]

while not done:
    action = agent.choose_action(state)
    state, _, done = env.step(action)
    path.append(state)

print("Optimal path found:", path)