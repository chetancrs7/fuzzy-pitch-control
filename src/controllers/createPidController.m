function controller = createPidController(config, actuatorSettings)
%CREATEPIDCONTROLLER PID pitch controller, ready for a simulation.
%   CONTROLLER = CREATEPIDCONTROLLER() uses the values from pidConfig.
%   CONTROLLER = CREATEPIDCONTROLLER(CONFIG) uses a changed copy of them.
%   CONTROLLER = CREATEPIDCONTROLLER(CONFIG, ACTUATORSETTINGS) checks the limits
%   against a changed copy of actuatorConfig.
%
%   CONTROLLER has the fields that simulateClosedLoop needs from any
%   controller:
%     name         - Short name for figures and file names.
%     initialState - Everything the controller remembers, before the first
%                    measurement. Starting from it again resets the controller.
%     update       - Function that calculates one command:
%                      [state, pitchRateCommandDeg] = controller.update( ...
%                          state, rotorSpeed, referenceRotorSpeed, time)
%
%   CONTROLLER itself never changes. The memory is in STATE, which the caller
%   keeps, so one controller can serve any number of simulations. No toolbox is
%   required.

arguments
    config (1,1) struct = pidConfig()
    actuatorSettings (1,1) struct = actuatorConfig()
end

validatePidConfiguration(config, actuatorSettings);

controller.name = "pid";
controller.initialState = createPidControllerState(config);
controller.update = @(state, rotorSpeed, referenceRotorSpeed, time) ...
    updatePidController(config, state, rotorSpeed, referenceRotorSpeed, time);
end
