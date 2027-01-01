function controller = createFuzzyController(config, actuatorSettings)
%CREATEFUZZYCONTROLLER Fuzzy pitch controller, ready for a simulation.
%   CONTROLLER = CREATEFUZZYCONTROLLER() uses the values from fuzzyConfig.
%   CONTROLLER = CREATEFUZZYCONTROLLER(CONFIG) uses a changed copy of them.
%   CONTROLLER = CREATEFUZZYCONTROLLER(CONFIG, ACTUATORSETTINGS) checks the
%   scaling against a changed copy of actuatorConfig.
%
%   CONTROLLER has the fields that simulateClosedLoop needs from any
%   controller:
%     name         - Short name for figures and file names.
%     initialState - Everything the controller remembers, before the first
%                    measurement.
%     update       - Function that calculates one command:
%                      [state, pitchRateCommandDeg] = controller.update( ...
%                          state, rotorSpeed, referenceRotorSpeed, time)
%
%   CONTROLLER itself never changes. The memory is in STATE, which the caller
%   keeps, so one controller can serve any number of simulations. Fuzzy Logic
%   Toolbox is required.

arguments
    config (1,1) struct = fuzzyConfig()
    actuatorSettings (1,1) struct = actuatorConfig()
end

fis = createPitchFIS(config, actuatorSettings);

controller.name = "fuzzy";
controller.initialState = createFuzzyControllerState();
controller.update = @(state, rotorSpeed, referenceRotorSpeed, time) ...
    updateFuzzyController(config, fis, state, rotorSpeed, referenceRotorSpeed, time);
end
