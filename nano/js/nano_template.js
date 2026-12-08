
// Per-fetch AJAX timeout. Kept at the historical value so slow clients behave
// the same, but named now that the failure path is observable.
var NANO_TEMPLATE_FETCH_TIMEOUT_MS = 1000;
// Total fetch attempts per template: the initial request plus one retry.
var NANO_TEMPLATE_FETCH_ATTEMPTS = 2;

var NanoTemplate = function () {

	var _templateData = {};

	var _templates = {};
	var _compiledTemplates = {};

	var _helpers = {};

	var init = function () {
		// We store templateData in the body tag, it's as good a place as any
		_templateData = $('body').data('templateData');

		if (_templateData == null)
		{
			NanoUtility.logError('NanoUI: template data did not load correctly.');
			NanoUtility.showFatalError('NanoUI failed to load', 'The template list for this window was missing. Close and reopen the window.');
			return;
		}

		loadNextTemplate();
	};

	var reportTemplateFailure = function (key, url, detail) {
		var message = 'Template "' + key + '" (' + url + ') failed to load after ' + NANO_TEMPLATE_FETCH_ATTEMPTS + ' attempt(s)';
		if (detail)
		{
			message += ': ' + detail;
		}

		NanoUtility.logError('NanoUI: ' + message);
		NanoUtility.showFatalError('NanoUI template failed to load', message + '. Close and reopen the window.');
	};

	var fetchTemplate = function (key, attempt) {
		var url = _templateData[key];

		$.ajax({
				url: url,
				// Disabling caching using jQuery's hack seems to break Nano in some obscure cases on BYOND 512.
				// Oh well.
				//cache: false,
				// dataType forces the incoming data to be parsed a certain way and this breaks on certain PCs
				// or so it seems. Commenting it out may fix the issue since it leaves it up to ajax itself
				// to determine what the input data is, based on the data itself. Please port everything
				// TO TGUI ALREADY PLEASE END THIS STUPID BUG AAAAA
				//dataType: 'html',
				timeout: NANO_TEMPLATE_FETCH_TIMEOUT_MS
			})
			.done(function(templateMarkup) {

				templateMarkup += '<div class="clearBoth"></div>';

				try
				{
					NanoTemplate.addTemplate(key, templateMarkup);
				}
				catch(error)
				{
					reportTemplateFailure(key, url, 'could not register template: ' + ((error && error.message) ? error.message : error));
					return;
				}

				delete _templateData[key];

				loadNextTemplate();
			})
			.fail(function (xhr, status, errorThrown) {
				if (attempt < NANO_TEMPLATE_FETCH_ATTEMPTS)
				{
					fetchTemplate(key, attempt + 1);
					return;
				}

				reportTemplateFailure(key, url, status + (errorThrown ? ' (' + errorThrown + ')' : ''));
			});
	};

	var loadNextTemplate = function () {
		// we count the number of templates for this ui so that we know when they've all been rendered
		var templateCount = Object.size(_templateData);

		if (!templateCount)
		{
			$(document).trigger('templatesLoaded');
			return;
		}

		// load markup for one template at a time, in order, and register it
		for (var key in _templateData)
		{
			if (!_templateData.hasOwnProperty(key))
			{
				continue;
			}

			fetchTemplate(key, 1);

			return;
		}
	}

	var compileTemplates = function () {

		for (var key in _templates) {
			try {
				_compiledTemplates[key] = doT.template(_templates[key], null, _templates)
			}
			catch (error) {
				alert(error.message);
			}
		}
	};

	return {
		init: function () {
			init();
		},
		addTemplate: function (key, templateString) {
			_templates[key] = templateString;
		},
		templateExists: function (key) {
			return _templates.hasOwnProperty(key);
		},
		parse: function (templateKey, data) {
			if (!_compiledTemplates.hasOwnProperty(templateKey) || !_compiledTemplates[templateKey]) {
				if (!_templates.hasOwnProperty(templateKey)) {
					alert('ERROR: Template "' + templateKey + '" does not exist in _compiledTemplates!');
					return '<h2>Template error (does not exist)</h2>';
				}
				compileTemplates();
			}
			if (typeof _compiledTemplates[templateKey] != 'function') {
				alert(_compiledTemplates[templateKey]);
				alert('ERROR: Template "' + templateKey + '" failed to compile!');
				return '<h2>Template error (failed to compile)</h2>';
			}
			return _compiledTemplates[templateKey].call(this, data['data'], data['config'], _helpers);
		},
		addHelper: function (helperName, helperFunction) {
			if (typeof helperFunction !== 'function') {
				alert('NanoTemplate.addHelper failed to add ' + helperName + ' as it is not a function.');
				return;
			}

			_helpers[helperName] = helperFunction;
		},
		addHelpers: function (helpers) {
			for (var helperName in helpers) {
				if (!helpers.hasOwnProperty(helperName))
				{
					continue;
				}
				NanoTemplate.addHelper(helperName, helpers[helperName]);
			}
		},
		removeHelper: function (helperName) {
			if (helpers.hasOwnProperty(helperName))
			{
				delete _helpers[helperName];
			}
		}
	}
}();


