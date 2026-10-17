package com.pandora.server.requests;

import java.util.List;

public record GoalHomeView(long revision, List<GoalView> goals) {
    public GoalHomeView { goals = List.copyOf(goals); }
}
