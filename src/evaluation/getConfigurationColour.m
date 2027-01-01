function colour = getConfigurationColour(configuration)
%GETCONFIGURATIONCOLOUR The same colour for a configuration in every figure.
%   COLOUR = GETCONFIGURATIONCOLOUR(CONFIGURATION) takes one element of
%   comparisonConfig().configurations. Blue tones stand for the fuzzy controller and
%   orange tones for the PID controller. The darker tone belongs to the tuned settings.

arguments
    configuration (1,1) struct
end

colours.fuzzy_original = [0.145 0.490 0.878];
colours.pid_original = [0.957 0.447 0.188];
colours.fuzzy_tuned = [0.050 0.200 0.440];
colours.pid_tuned = [0.520 0.170 0.030];
colour = colours.(configuration.controllerType + "_" + configuration.settings);
end
