function wind = addTurbulence(wind, settings, rotorRadius, duration)
%ADDTURBULENCE Let the wind speed fluctuate around a wind profile.
%   WIND = ADDTURBULENCE(WIND, SETTINGS, ROTORRADIUS, DURATION) adds turbulence to
%   a profile from createWindProfile, which becomes the mean wind speed. The
%   profile is returned unchanged while SETTINGS.isEnabled is false.
%
%   Inputs:
%     settings    - Structure in the format of disturbanceConfig().turbulence.
%     rotorRadius - (m)
%     duration    - Length of the simulation (s). See generateTurbulence.
%
%   The result has the fields of any wind profile and two more:
%     meanAt              - Function that returns the mean wind speed (m/s).
%     turbulenceIntensity - Copy of SETTINGS.intensity (-).
%   When the mean wind speed changes, the fluctuations grow and shrink with it.
%
%   Example:
%     settings = disturbanceConfig().turbulence;
%     settings.isEnabled = true;
%     wind = addTurbulence(createWindProfile("constant", 18), settings, 63, 600);
%     plot(wind.time, wind.values)

arguments
    wind (1,1) struct
    settings (1,1) struct
    rotorRadius (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
    duration (1,1) double {mustBeReal, mustBeFinite, mustBePositive}
end

validateTurbulenceConfiguration(settings);
if ~settings.isEnabled
    return
end

meanAt = wind.valueAt;
time = (0:settings.sampleTime:duration).';
averageWindSpeed = mean(meanAt(time));
[time, turbulence] = generateTurbulence(settings, averageWindSpeed, rotorRadius, duration);
relativeTurbulence = griddedInterpolant(time, turbulence / averageWindSpeed, "linear", "nearest");

wind.turbulenceIntensity = settings.intensity;
wind.meanAt = meanAt;
wind.valueAt = @(time) meanAt(time) .* (1 + relativeTurbulence(time));
wind.method = wind.method + " with turbulence";
wind.time = unique([wind.time; time]);
wind.values = wind.valueAt(wind.time);

% Cutting off the lowest values would hide the problem and change the mean.
[lowest, index] = min(wind.values);
if lowest <= 0
    error("fuzzyPitch:addTurbulence:windTooLow", ...
        "With an intensity of %g %%, the wind speed falls to %.1f m/s at %.1f s. " + ...
        "Use a lower intensity.", 100 * settings.intensity, lowest, wind.time(index));
end
end
