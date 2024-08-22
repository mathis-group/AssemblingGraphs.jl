import numpy as np
import networkx as nx
from typing import List, Tuple, Dict
from collections import defaultdict

class GraphBuildingEnv:
    def __init__(self, target_graph: nx.Graph):
        self.target_graph = target_graph
        self.available_graphs = [
            nx.path_graph(2),
            nx.path_graph(3)
        ]
        self.current_graph = nx.Graph()
        self.steps = 0

    def reset(self):
        self.current_graph = nx.Graph()
        self.available_graphs = [
            nx.path_graph(2),
            nx.path_graph(3)
        ]
        self.steps = 0
        return self._get_state()

    def step(self, action: Tuple[int, int, int, int]):
        graph_a_idx, node_a, graph_b_idx, node_b = action
        graph_a = self.available_graphs[graph_a_idx]
        graph_b = self.available_graphs[graph_b_idx]

        new_graph = nx.disjoint_union(graph_a, graph_b)
        node_a_in_new = list(graph_a.nodes())[node_a]
        node_b_in_new = list(graph_b.nodes())[node_b] + graph_a.number_of_nodes() - 1
        # print(node_a, node_b)
        # print(graph_a.nodes(), graph_b.nodes())
        # print(new_graph)
        # print(new_graph.nodes())
        # print(node_a_in_new, node_b_in_new)
        # print("++++++++")
        new_graph = nx.contracted_nodes(new_graph, node_a_in_new, node_b_in_new)

        self.current_graph = new_graph
        self.available_graphs.append(new_graph)
        self.steps += 1

        done = nx.is_isomorphic(self.current_graph, self.target_graph)
        reward = -1 if not done else 100 - self.steps

        return self._get_state(), reward, done

    def _get_state(self):
        return (self.current_graph.number_of_nodes(), 
                self.current_graph.number_of_edges(), 
                len(self.available_graphs))

class DynamicQLearningAgent:
    def __init__(self, env: GraphBuildingEnv):
        self.env = env
        self.q_table = defaultdict(lambda: defaultdict(float))
        self.alpha = 0.1
        self.gamma = 0.99
        self.epsilon = 0.1

    def get_action(self, state: Tuple[int, int, int]) -> Tuple[int, int, int, int]:
        if np.random.rand() < self.epsilon:
            return self._random_action()
        else:
            return max(self._get_possible_actions(state), 
                       key=lambda a: self.q_table[state][a])

    def _random_action(self) -> Tuple[int, int, int, int]:
        graph_a_idx = np.random.randint(0, len(self.env.available_graphs))
        graph_b_idx = np.random.randint(0, len(self.env.available_graphs))
        node_a = np.random.randint(0, self.env.available_graphs[graph_a_idx].number_of_nodes())
        node_b = np.random.randint(0, self.env.available_graphs[graph_b_idx].number_of_nodes())
        return (graph_a_idx, node_a, graph_b_idx, node_b)

    def _get_possible_actions(self, state: Tuple[int, int, int]) -> List[Tuple[int, int, int, int]]:
        actions = []
        for i, graph_a in enumerate(self.env.available_graphs):
            for j, graph_b in enumerate(self.env.available_graphs):
                for node_a in graph_a.nodes():
                    for node_b in graph_b.nodes():
                        actions.append((i, node_a, j, node_b))
        return actions

    def update(self, state: Tuple[int, int, int], action: Tuple[int, int, int, int], 
               reward: float, next_state: Tuple[int, int, int]):
        current_q = self.q_table[state][action]
        max_next_q = max(self.q_table[next_state].values()) if self.q_table[next_state] else 0
        new_q = (1 - self.alpha) * current_q + self.alpha * (reward + self.gamma * max_next_q)
        self.q_table[state][action] = new_q

def train(env: GraphBuildingEnv, agent: DynamicQLearningAgent, episodes: int):
    for episode in range(episodes):
        state = env.reset()
        done = False
        total_reward = 0

        print(f"Episode {episode}")

        while not done:
            action = agent.get_action(state)
            next_state, reward, done = env.step(action)
            agent.update(state, action, reward, next_state)
            state = next_state
            total_reward += reward
            print(f"Steps:{agent.env.steps}, Reward:{total_reward}")

        if episode % 100 == 0:
            print(f"Episode {episode}, Total Reward: {total_reward}, Steps: {env.steps}")

# Example usage
target_graph = nx.cycle_graph(4)
env = GraphBuildingEnv(target_graph)
agent = DynamicQLearningAgent(env)
train(env, agent, 10000)