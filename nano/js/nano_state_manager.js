// How much of the raw initial-data blob to include in the console error when
// it cannot be parsed. The full blob can be hundreds of KB; this is enough to
// identify the offending byte without flooding the console.
var NANO_STATE_MANAGER_ERROR_SNIPPET_CHARS = 200;

// NanoStateManager handles data from the server and uses it to render templates
NanoStateManager = function ()
{
	// _isInitialised is set to true when all of this ui's templates have been processed/rendered
	var _isInitialised = false;

	// the array of template names to use for this ui
	var _templates = null;
	// the data for this ui
	var _data = null;
	// new data which arrives before _isInitialised is true is stored here for processing later
	var _earlyUpdateData = null;

	// this is an array of callbacks which are called when new data arrives, before it is processed
	var _beforeUpdateCallbacks = {};
	// this is an array of callbacks which are called when new data arrives, before it is processed
	var _afterUpdateCallbacks = {};

	// this is an array of state objects, these can be used to provide custom javascript logic
	var _states = {};

	var _currentState = null;

	var parseBYOND = function (jsonString) //Parses BYOND's JSON format for NaNs and infinities into those values instead of just objects
	{
		return JSON.parse(jsonString, function(key, value)
		{
			if (typeof value === 'object' && value !== null && value.__number__)
			{
				return parseFloat(value.__number__);
			}
			return value;
		});
	};

	// the init function is called when the ui has loaded
	// this function sets up the templates and base functionality
	var init = function ()
	{
		// We store initialData and templateData in the body tag, it's as good a place as any
		var uiKey = $('body').attr('data-ui-key') || '(unknown)';
		var rawAttr = $('body').attr('data-initial-data');

		try
		{
			// The server sends nano_escape_attr(json_encode(...)); the browser has
			// already decoded the HTML entities by the time attr() returns, so this
			// must NOT be url-decoded (the old mechanism did). json_encode() itself
			// drops the \proper/\improper markers.
			_data = JSON.parse(rawAttr);

			_data = parseBYOND(JSON.stringify(_data)); //Can't pass a reviver to data(), so this is the easiest way to parse the special BYOND values. Hilarious in a morbid sense.
		}
		catch (error)
		{
			// A single bad byte used to kill the whole UI with no explanation.
			// Log a bounded snippet so the offender can be identified later.
			var snippet = (typeof rawAttr === 'string')
				? rawAttr.substring(0, NANO_STATE_MANAGER_ERROR_SNIPPET_CHARS)
				: String(rawAttr);
			var reason = (error && error.message) ? error.message : String(error);
			NanoUtility.logError('NanoUI ' + uiKey + ' failed to parse initial data (' + reason + '): ' + snippet);
			NanoUtility.showFatalError('NanoUI failed to load data', 'The data for this window could not be read. Close and reopen the window.');
			return;
		}

		if (!_data || typeof _data !== 'object' || !_data.hasOwnProperty('config') || !_data.hasOwnProperty('data'))
		{
			NanoUtility.logError('NanoUI ' + uiKey + ' received initial data without config/data.');
			NanoUtility.showFatalError('NanoUI failed to load data', 'The data for this window was incomplete. Close and reopen the window.');
			return;
		}

		var stateKey = 'default';
		if (_data['config'].hasOwnProperty('stateKey') && _data['config']['stateKey'])
		{
			stateKey = _data['config']['stateKey'].toLowerCase();
		}

		NanoStateManager.setCurrentState(stateKey);

		$(document).on('templatesLoaded', function () {
			doUpdate(_data);

			_isInitialised = true;
		});
	};

	// Receive update data from the server
	var receiveUpdateData = function (jsonString)
	{
		var updateData;
		try
		{
			// parse the JSON string from the server into a JSON object
			updateData = parseBYOND(jsonString);
		}
		catch (error)
		{
			var reason = (error && error.message) ? error.message : String(error);
			NanoUtility.logError('NanoUI update data could not be parsed: ' + reason);
			NanoUtility.showFatalError('NanoUI update failed', 'This window received data it could not read. Close and reopen the window.');
			return;
		}

		if (!updateData.hasOwnProperty('data'))
		{
			if (_data && _data.hasOwnProperty('data'))
			{
				updateData['data'] = _data['data'];
			}
			else
			{
				updateData['data'] = {};
			}
		}

		if (_isInitialised) // all templates have been registered, so render them
		{
			// The update was read and is about to render, so an earlier update
			// failure notice no longer describes the window.
			NanoUtility.clearFatalError();
			doUpdate(updateData);
		}
		else
		{
			_data = updateData; // all templates have not been registered. We set _data directly here which will be applied after the template is loaded with the initial data
		}
	};

	// This function does the update by calling the methods on the current state
	var doUpdate = function (data)
	{
		if (_currentState == null)
		{
			return;
		}

		data = _currentState.onBeforeUpdate(data);

		if (data === false)
		{
			alert('data is false, return');
			return; // A beforeUpdateCallback returned a false value, this prevents the render from occuring
		}

		_data = data;

		_currentState.onUpdate(_data);

		_currentState.onAfterUpdate(_data);
	};

	// Execute all callbacks in the callbacks array/object provided, updateData is passed to them for processing and potential modification
	var executeCallbacks = function (callbacks, data)
	{
		for (var key in callbacks)
		{
			if (callbacks.hasOwnProperty(key) && typeof callbacks[key] === 'function')
			{
				data = callbacks[key].call(this, data);
			}
		}

		return data;
	};

	return {
		init: function ()
		{
			init();
		},
		receiveUpdateData: function (jsonString)
		{
			receiveUpdateData(jsonString);
		},
		addBeforeUpdateCallback: function (key, callbackFunction)
		{
			_beforeUpdateCallbacks[key] = callbackFunction;
		},
		addBeforeUpdateCallbacks: function (callbacks) {
			for (var callbackKey in callbacks) {
				if (!callbacks.hasOwnProperty(callbackKey))
				{
					continue;
				}
				NanoStateManager.addBeforeUpdateCallback(callbackKey, callbacks[callbackKey]);
			}
		},
		removeBeforeUpdateCallback: function (key)
		{
			if (_beforeUpdateCallbacks.hasOwnProperty(key))
			{
				delete _beforeUpdateCallbacks[key];
			}
		},
		executeBeforeUpdateCallbacks: function (data) {
			return executeCallbacks(_beforeUpdateCallbacks, data);
		},
		addAfterUpdateCallback: function (key, callbackFunction)
		{
			_afterUpdateCallbacks[key] = callbackFunction;
		},
		addAfterUpdateCallbacks: function (callbacks) {
			for (var callbackKey in callbacks) {
				if (!callbacks.hasOwnProperty(callbackKey))
				{
					continue;
				}
				NanoStateManager.addAfterUpdateCallback(callbackKey, callbacks[callbackKey]);
			}
		},
		removeAfterUpdateCallback: function (key)
		{
			if (_afterUpdateCallbacks.hasOwnProperty(key))
			{
				delete _afterUpdateCallbacks[key];
			}
		},
		executeAfterUpdateCallbacks: function (data) {
			return executeCallbacks(_afterUpdateCallbacks, data);
		},
		addState: function (state)
		{
			if (!(state instanceof NanoStateClass))
			{
				alert('ERROR: Attempted to add a state which is not instanceof NanoStateClass');
				return;
			}
			if (!state.key)
			{
				alert('ERROR: Attempted to add a state with an invalid stateKey');
				return;
			}
			_states[state.key] = state;
		},
		setCurrentState: function (stateKey)
		{
			if (typeof stateKey == 'undefined' || !stateKey) {
				alert('ERROR: No state key was passed!');
				return false;
			}
			if (!_states.hasOwnProperty(stateKey))
			{
				alert('ERROR: Attempted to set a current state which does not exist: ' + stateKey);
				return false;
			}

			var previousState = _currentState;

			_currentState = _states[stateKey];

			if (previousState != null) {
				previousState.onRemove(_currentState);
			}

			_currentState.onAdd(previousState);

			return true;
		},
		getCurrentState: function ()
		{
			return _currentState;
		}
	};
} ();
