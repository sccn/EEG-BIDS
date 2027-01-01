function test_bids_export_casecollision
% Reject recording names that differ only in letter case.
    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = eeg_checkset(EEG);
    data = {pop_select(EEG, 'channel', [3 4], 'point', [1 128]), ...
            pop_select(EEG, 'channel', [3 4], 'point', [129 256])};

    % Name, tasks, sessions, expected error (empty for successful exports).
    cases = {
        'caseCollision',     {'rest', 'Rest'},    [1 1], 'letter case';
        'exactDuplicate',    {'rest', 'rest'},    [1 1], 'does not have unique task';
        'differentSessions', {'rest', 'Rest'},    [1 2], '';
        'differentTasks',    {'rest', 'oddball'}, [1 1], '';
    };
    failures = 0;
    for k = 1:size(cases, 1)
        try
            checkExport(data, cases{k, 2:end});
            fprintf('PASS %s\n', cases{k, 1});
        catch err
            failures = failures + 1;
            fprintf('FAIL %s: %s\n', cases{k, 1}, getReport(err, 'basic'));
        end
    end
    assert(failures == 0, '%d export cases failed', failures);
end

function checkExport(data, tasks, sessions, expectedError)
    folder = tempname;
    mkdir(folder);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    target = fullfile(folder, 'bids');
    for i = 1:numel(data)
        EEG = data{i};
        EEG.subject = 'S1';
        EEG.session = sessions(i);
        EEG.run = 1;
        EEG.task = tasks{i};
        EEG = eeg_checkset(EEG);
        ALLEEG(i) = pop_saveset(EEG, 'filename', sprintf('source%d.set', i), ...
                               'filepath', folder, 'savemode', 'onefile');
    end
    STUDY = struct('task', 'rest', 'datasetinfo', ...
                   struct('subject', {ALLEEG.subject}, 'session', num2cell(sessions)));

    message = '';
    try
        pop_exportbids(STUDY, ALLEEG, 'targetdir', target, 'tInfo', struct('PowerLineFrequency', 60));
    catch err
        message = err.message;
    end
    recordings = dir(fullfile(target, '**', '*_eeg.set'));
    if ~isempty(expectedError)
        assert(contains(message, expectedError), 'Expected "%s", got "%s" (%d recordings)', ...
               expectedError, message, numel(recordings));
        assert(isempty(recordings), 'Rejected export wrote %d recordings', numel(recordings));
        return;
    end

    assert(isempty(message), 'Unexpected export error: %s', message);
    assert(numel(recordings) == numel(data), 'Expected two recordings');
    for i = 1:numel(data)
        file = recordings(endsWith({recordings.name}, ['_task-' tasks{i} '_eeg.set']));
        assert(isscalar(file), 'Expected one recording for task %s', tasks{i});
        if sessions(1) ~= sessions(2)
            assert(~isempty(regexp(file.name, sprintf('_ses-0*%d_', sessions(i)), 'once')), ...
                   'Unexpected session in %s', file.name);
        end
        disk = pop_loadset('filename', file.name, 'filepath', file.folder);
        assert(isequal(disk.data, data{i}.data), 'Exported samples changed for task %s', tasks{i});
        info = jsondecode(fileread(fullfile(file.folder, [file.name(1:end-4) '.json'])));
        assert(strcmp(info.TaskName, tasks{i}), 'Task name changed in %s', file.name);
    end
end
