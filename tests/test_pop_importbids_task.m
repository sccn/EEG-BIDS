function test_pop_importbids_task
% Check task labels in the returned study and in the saved study and datasets.
    sample = fullfile(fileparts(which('eeglab')), 'sample_data');
    EEG = pop_loadset('filename', 'eeglab_data.set', 'filepath', sample);
    EEG = eeg_checkset(EEG);
    first = pop_select(EEG, 'channel', [3 4], 'point', [1 128]);
    second = pop_select(EEG, 'channel', [3 4], 'point', [129 256]);

    % Folder, filename entities, study task, dataset tasks, import options
    cases = {
        'one',      {''},                        '',             {''},               {};
        'two',      {''},                        '',             {''},               {};
        'rest',     {'_task-rest'},              'task-rest',    {'rest'},           {};
        'last',     {'_task-rest', ''},          '',             {'rest', ''},       {};
        'first',    {'', '_task-oddball'},       'task-oddball', {'', 'oddball'},    {};
        'acq',      {'_acq-mytask'},             '',             {''},               {};
        'filtered', {'_task-rest', ''},          'task-rest',    {'rest'},           {'bidstask', 'rest'};
        'skipped',  {'_task-rest', '_task-other'}, 'task-rest',  {'rest'},           {};
        'run',      {'_task-rest_run-01'},       'task-rest',    {'rest'},           {};
    };
    failures = 0;
    for k = 1:size(cases, 1)
        try
            checkImport({first, second}, cases{k, :});
            fprintf('PASS %s\n', cases{k, 1});
        catch err
            failures = failures + 1;
            fprintf('FAIL %s: %s\n', cases{k, 1}, getReport(err, 'basic'));
        end
    end
    assert(failures == 0, '%d task cases failed', failures);
end

function checkImport(data, name, entities, studyTask, tasks, options)
    folder = tempname;
    root = fullfile(folder, name);
    out = fullfile(folder, 'out');
    mkdir(root);
    cleanup = onCleanup(@() rmdir(folder, 's'));
    writeText(fullfile(root, 'dataset_description.json'), '{"Name":"test","BIDSVersion":"1.9.0"}');
    participants = sprintf('participant_id\n');
    for i = 1:numel(entities)
        subject = sprintf('sub-%02d', i);
        participants = [participants subject newline];
        eegDir = fullfile(root, subject, 'eeg');
        mkdir(eegDir);
        filename = [subject entities{i} '_eeg.set'];
        if strcmp(name, 'skipped') && i == 2
            writeText(fullfile(eegDir, filename), 'Unreadable recording');
        else
            pop_saveset(data{i}, 'filename', filename, 'filepath', eegDir);
        end
    end
    writeText(fullfile(root, 'participants.tsv'), participants);

    [S, A] = pop_importbids(root, 'outputdir', out, 'bidsevent', 'off', 'bidschanloc', 'off', options{:});
    saved = load(fullfile(out, [name '.study']), '-mat', 'STUDY');
    fprintf('%s: count %d, study task "%s", saved "%s"\n', name, numel(A), S.task, saved.STUDY.task);
    assert(numel(A) == numel(tasks), 'Unexpected dataset count');
    failed = S.etc.bidsimportinfo.faileddatasets;
    if strcmp(name, 'skipped')
        assert(numel(failed) == 1 && endsWith(failed{1}, 'sub-02_task-other_eeg.set'));
    else
        assert(isempty(failed), 'Unexpected skipped file');
    end
    assert(numel(S.datasetinfo) == numel(tasks) && numel(saved.STUDY.datasetinfo) == numel(tasks));
    checkTask(S.task, studyTask);
    checkTask(saved.STUDY.task, studyTask);
    for i = 1:numel(A)
        disk = pop_loadset('filename', A(i).filename, 'filepath', A(i).filepath);
        assert(isequal(disk.data, data{i}.data), 'Saved samples changed');
        checkTask(A(i).task, tasks{i});
        checkTask(disk.task, tasks{i});
        checkTask(S.datasetinfo(i).task, tasks{i});
        checkTask(saved.STUDY.datasetinfo(i).task, tasks{i});
    end
end

function checkTask(actual, expected)
    assert(ischar(actual) && strcmp(actual, expected), 'Expected task "%s", got "%s"', expected, actual);
end

function writeText(file, contents)
    fid = fopen(file, 'wt');
    fprintf(fid, '%s', contents);
    fclose(fid);
end
