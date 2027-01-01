function wind = createExperimentWind(settings, rotorRadius, duration)
%CREATEEXPERIMENTWIND Wind speed of an experiment, with its turbulence.
%   WIND = CREATEEXPERIMENTWIND(SETTINGS, ROTORRADIUS, DURATION) creates the
%   profile that the field wind of an experiment describes. DURATION is the
%   length of the simulation (s), and ROTORRADIUS is in m.
%
%   SETTINGS has the fields type, windSpeeds, startTime, rampDuration and
%   turbulence. Files from before turbulence existed have no such field, and
%   their wind has none.

arguments
    settings (1,1) struct
    rotorRadius (1,1) double {mustBePositive}
    duration (1,1) double {mustBePositive}
end

wind = createWindProfile(settings.type, settings.windSpeeds, ...
    StartTime=settings.startTime, RampDuration=settings.rampDuration);
if isfield(settings, "turbulence")
    wind = addTurbulence(wind, settings.turbulence, rotorRadius, duration);
end
end
