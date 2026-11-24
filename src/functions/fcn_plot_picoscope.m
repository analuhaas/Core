function figureHandle = fcn_plot_picoscope(channelData, numSamples, timeIntervalNanoSeconds, channelLetters, probeUnit, picoSerialNumbers, secondsPerDivision)
%FCN_PLOT_PICOSCOPE plots each scope's channels in its own subplot

numScopes = numel(channelData);

figure_name = 'PicoScope 4000 Series (A API) - Multi-scope Block Capture';

% Reuse figure if already plotted before
figureHandle = findobj(groot, 'Type', 'figure', 'Name', figure_name);
if isempty(figureHandle)
    figureHandle = figure('Name', figure_name, 'NumberTitle', 'off');
else
    figureHandle = figureHandle(1);
    figure(figureHandle);
    clf(figureHandle);
end

for s = 1:numScopes

    subplot(numScopes, 1, s);
    hold on;

    timeNs = double(timeIntervalNanoSeconds{s}) * double(0:numSamples{s} - 1);
    timeMs = timeNs / 1e6;

    numChannels = numel(channelData{s});
    legendEntries = cell(1, numChannels);

    for i = 1:numChannels

        plot(timeMs, channelData{s}{i});
        legendEntries{i} = sprintf('Channel %s (%s)', channelLetters{s}(i), probeUnit{s}{i});

    end

    hold off;

    title(sprintf('PicoScope %d (%s) capture', s, picoSerialNumbers{s}));
    xlabel('Time (ms)');

    uniqueUnits = unique(probeUnit{s});
    if (isscalar(uniqueUnits))
        ylabel(sprintf('Amplitude (%s)', uniqueUnits{1}));
    else
        ylabel('Amplitude (see legend for units)');
    end

    grid on;
    legend(legendEntries);

end

end
