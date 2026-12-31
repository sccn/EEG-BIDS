function test_pop_exportbids_imported
% Export unchanged BIDS imports and read the recordings back.
    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = eeg_checkset(EEG);
    first = pop_select(EEG, 'channel', [3 4], 'point', [1 128]);
    second = pop_select(EEG, 'channel', [3 4], 'point', [129 256]);

    % Name, recordings, participants.json, bidsevent, bidschanloc
    cases = {
        'participants', {first},         true,  'on',  'off';
        'noDescription', {first},        false, 'on',  'off';
        'noEvents',     {first},         false, 'off', 'off';
        'twoSubjects',  {first, second}, true,  'on',  'off';
        'electrodes',   {first},         true,  'on',  'on';
    };
    failures = 0;
    for k = 1:size(cases, 1)
        try
            checkExport(cases{k, 2:end});
            fprintf('PASS %s\n', cases{k, 1});
        catch err
            failures = failures + 1;
            fprintf('FAIL %s: %s\n', cases{k, 1}, getReport(err, 'basic'));
        end
    end
    assert(failures == 0, '%d export cases failed', failures);
end

function checkExport(data, description, events, channels)
    folder = tempname;
    root = fullfile(folder, 'source');
    target = fullfile(folder, 'target');
    mkdir(root);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    if description
        writeText(fullfile(root, 'participants.json'), '{"participant_id":{"Description":"Subject identifier"}}');
    end
    participants = sprintf('participant_id\n');
    for i = 1:numel(data)
        subject = sprintf('sub-%02d', i);
        participants = [participants subject newline];
        eegDir = fullfile(root, subject, 'eeg');
        mkdir(eegDir);
        base = fullfile(eegDir, [subject '_task-rest']);
        pop_saveset(data{i}, 'filename', [subject '_task-rest_eeg.set'], 'filepath', eegDir);
        writeText([base '_eeg.json'], '{"TaskName":"rest","PowerLineFrequency":50}');
        writeText([base '_events.tsv'], sprintf('onset\tduration\tvalue\n0.01\t0\tstim\n'));
        writeText([base '_events.json'], '{"value":{"Description":"Event type"}}');
        if strcmp(channels, 'on')
            labels = {data{i}.chanlocs.labels};
            writeText([base '_channels.tsv'], sprintf('name\ttype\tunits\n%s\tEEG\tuV\n%s\tEEG\tuV\n', labels{:}));
            writeText([base '_electrodes.tsv'], ...
                sprintf('name\tx\ty\tz\n%s\t-32\t77\t19\n%s\t32\t77\t19\n', labels{:}));
            writeText([base '_coordsystem.json'], ...
                '{"EEGCoordinateSystem":"CapTrak","EEGCoordinateUnits":"mm"}');
        end
    end
    writeText(fullfile(root, 'participants.tsv'), participants);

    options = {'bidstask', 'rest', 'bidsevent', events, 'bidschanloc', channels};
    [S, A] = pop_importbids(root, 'outputdir', fullfile(folder, 'out'), options{:});
    assert(isempty(S.etc.bidsimportinfo.faileddatasets) && numel(A) == numel(data));
    assert(A(1).BIDS.scannedElectrodes == strcmp(channels, 'on'), 'Unexpected scannedElectrodes flag');
    [~, A2] = pop_exportbids(S, A, 'targetdir', target);
    [study, recordings] = pop_importbids(target, 'outputdir', fullfile(folder, 'readback'), options{:});
    assert(isempty(study.etc.bidsimportinfo.faileddatasets) && numel(recordings) == numel(data));
    for i = 1:numel(data)
        subject = sprintf('sub-%02d', i);
        disk = pop_loadset('filename', [subject '_task-rest_eeg.set'], 'filepath', fullfile(target, subject, 'eeg'));
        assert(isequal(disk.data, data{i}.data), 'Exported samples changed');
        assert(isequal(A2(i).BIDS.scannedElectrodes, A(i).BIDS.scannedElectrodes));
        assert(isequal(A2(i).BIDS.sourcefile, A(i).BIDS.sourcefile));
        assert(strcmp(recordings(i).task, 'rest'));
        if strcmp(events, 'on')
            event = recordings(i).event;
            assert(numel(event) == 1 && strcmp(event.type, 'stim'));
            assert(abs(event.latency - 2.28) < 1e-6);
        end
    end
    try
        pop_exportbids(S, A, 'targetdir', fullfile(folder, 'invalid'), 'notAnOption', 1);
        error('Unknown export option was accepted');
    catch err
        assert(contains(err.message, 'undefined argument'), '%s', err.message);
    end
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, '%s', contents);
    fclose(fid);
end
