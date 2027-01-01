# Wind disturbances

The experiments with wind that changes in a planned way already exist. They are the
five scenarios of [simulationConfig.m](../../config/simulationConfig.m): constant wind, a
sudden increase, a gradual increase, a gradual decrease and several changes.
[runScenarios.m](../closed_loop_validation/runScenarios.m) runs them with both
controllers.

[turbulent_wind](../turbulent_wind) contains the experiments with random wind.
