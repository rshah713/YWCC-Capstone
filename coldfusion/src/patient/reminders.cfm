
<cfset dsn = "medical_management_app">

<cfparam name="url.patientUserId" default="1">
<cfif NOT isValid("integer", url.patientUserId)><cfset url.patientUserId = 1></cfif>
<cfset patientUserId = url.patientUserId>
<cfset baseUrl = "reminders.cfm?patientUserId=#patientUserId#">

<cfparam name="url.msg" default="">
<cfset messages = {
    created: "Reminder created.",
    updated: "Reminder updated.",
    deleted: "Reminder deleted."
}>
<cfset successMessage = structKeyExists(messages, url.msg) ? messages[url.msg] : "">

<cfset errors = []>
<cfset isPost = (cgi.request_method EQ "POST")>

<!--- Active prescriptions for this patient (used by the dropdown and to validate input) --->
<cfquery name="activeRx" datasource="#dsn#">
    SELECT prescription_id, name, dosage_amount, dosage_unit
    FROM prescription
    WHERE patient_user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
      AND end_datetz >= SYSDATETIMEOFFSET()
    ORDER BY name
</cfquery>

<!--- ===================== CREATE / UPDATE / DELETE ===================== --->
<cfif isPost>
    <cfset formAction = form.formAction ?: "">

    <!--- DELETE --->
    <cfif formAction EQ "delete">
        <cfif isValid("integer", form.reminderId ?: "")>
            <cftry>
                <cfquery datasource="#dsn#" result="deleteResult">
                    DELETE FROM medication_reminder
                    WHERE id = <cfqueryparam value="#form.reminderId#" cfsqltype="cf_sql_bigint">
                      AND patient_user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
                </cfquery>
                <cfif deleteResult.recordCount EQ 1>
                    <cflocation url="#baseUrl#&msg=deleted" addtoken="false">
                </cfif>
                <cfset arrayAppend(errors, "That reminder was not found, so nothing was deleted.")>
                <cfcatch type="database">
                    <cfset arrayAppend(errors, "The database could not delete the reminder: #cfcatch.message# #cfcatch.detail#")>
                </cfcatch>
            </cftry>
        <cfelse>
            <cfset arrayAppend(errors, "No reminder was selected to delete.")>
        </cfif>

    <!--- CREATE or UPDATE --->
    <cfelseif listFind("create,update", formAction)>
        <cfset rxId    = trim(form.prescriptionId ?: "")>
        <cfset remDate = trim(form.reminderDate ?: "")>
        <cfset remTime = trim(form.reminderTime ?: "")>
        <cfset tzOffset = trim(form.tzOffset ?: "")>

        <!--- Fall back to the server's UTC offset if the browser did not send one --->
        <cfif NOT isValid("integer", tzOffset) OR abs(tzOffset) GT 840>
            <cfset tzOffset = -(getTimeZoneInfo().utcTotalOffset / 60)>
        </cfif>

        <cfif NOT isValid("integer", rxId) OR NOT listFind(valueList(activeRx.prescription_id), rxId)>
            <cfset arrayAppend(errors, "Choose one of your active prescribed medications.")>
        </cfif>
        <cfif NOT reFind("^\d{4}-\d{2}-\d{2}$", remDate) OR NOT isDate(remDate)>
            <cfset arrayAppend(errors, "Enter a valid date.")>
        </cfif>
        <cfif NOT reFind("^\d{2}:\d{2}$", remTime)>
            <cfset arrayAppend(errors, "Enter a valid time.")>
        </cfif>
        <cfif NOT arrayLen(errors) AND parseDateTime(remDate & " " & remTime) LTE now()>
            <cfset arrayAppend(errors, "The reminder date and time must be in the future.")>
        </cfif>
        <cfif formAction EQ "update" AND NOT isValid("integer", form.reminderId ?: "")>
            <cfset arrayAppend(errors, "No reminder was selected to update.")>
        </cfif>

        <cfif NOT arrayLen(errors)>
            <cfset localDateTime = remDate & "T" & remTime & ":00">
            <cftry>
                <cfif formAction EQ "create">
                    <!--- medication_reminder.id is not auto-numbered, so take the next number.
                          UPDLOCK + HOLDLOCK stop two saves at the same moment from getting the same id. --->
                    <cftransaction>
                        <cfquery datasource="#dsn#">
                            INSERT INTO medication_reminder (id, patient_user_id, reminder_dtz, prescription_id)
                            SELECT ISNULL(MAX(id), 0) + 1,
                                   <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">,
                                   TODATETIMEOFFSET(CAST(<cfqueryparam value="#localDateTime#" cfsqltype="cf_sql_varchar"> AS datetime2),
                                                    <cfqueryparam value="#tzOffset#" cfsqltype="cf_sql_integer">),
                                   <cfqueryparam value="#rxId#" cfsqltype="cf_sql_bigint">
                            FROM medication_reminder WITH (UPDLOCK, HOLDLOCK)
                        </cfquery>
                    </cftransaction>
                    <cflocation url="#baseUrl#&msg=created" addtoken="false">
                <cfelse>
                    <cfquery datasource="#dsn#" result="updateResult">
                        UPDATE medication_reminder
                        SET prescription_id = <cfqueryparam value="#rxId#" cfsqltype="cf_sql_bigint">,
                            reminder_dtz    = TODATETIMEOFFSET(CAST(<cfqueryparam value="#localDateTime#" cfsqltype="cf_sql_varchar"> AS datetime2),
                                                               <cfqueryparam value="#tzOffset#" cfsqltype="cf_sql_integer">)
                        WHERE id = <cfqueryparam value="#form.reminderId#" cfsqltype="cf_sql_bigint">
                          AND patient_user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
                    </cfquery>
                    <cfif updateResult.recordCount EQ 1>
                        <cflocation url="#baseUrl#&msg=updated" addtoken="false">
                    </cfif>
                    <cfset arrayAppend(errors, "That reminder was not found, so nothing was updated.")>
                </cfif>
                <cfcatch type="database">
                    <cfset arrayAppend(errors, "The database could not save the reminder: #cfcatch.message# #cfcatch.detail#")>
                </cfcatch>
            </cftry>
        </cfif>
    </cfif>
</cfif>

<!--- ===================== READ ===================== --->
<cfquery name="patient" datasource="#dsn#">
    SELECT u.first_name, u.last_name
    FROM patient p
    JOIN [user] u ON u.user_id = p.user_id
    WHERE p.user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
</cfquery>

<!--- Date and time are converted in SQL so they show in the time zone they were saved in --->
<cfquery name="reminders" datasource="#dsn#">
    SELECT r.id,
           r.prescription_id,
           CONVERT(varchar(10), CAST(r.reminder_dtz AS date), 23)  AS reminder_date,
           CONVERT(varchar(5),  CAST(r.reminder_dtz AS time), 108) AS reminder_time,
           CASE WHEN r.reminder_dtz >= SYSDATETIMEOFFSET() THEN 1 ELSE 0 END AS is_upcoming,
           rx.name, rx.dosage_amount, rx.dosage_unit
    FROM medication_reminder r
    JOIN prescription rx ON rx.prescription_id = r.prescription_id
    WHERE r.patient_user_id = <cfqueryparam value="#patientUserId#" cfsqltype="cf_sql_bigint">
    ORDER BY r.reminder_dtz
</cfquery>

<cfquery name="upcoming" dbtype="query">
    SELECT * FROM reminders WHERE is_upcoming = 1
</cfquery>
<cfquery name="past" dbtype="query">
    SELECT * FROM reminders WHERE is_upcoming = 0
</cfquery>

<!--- Edit mode: ?edit=<reminder id> loads that reminder into the form --->
<cfparam name="url.edit" default="">
<cfset editing = {}>
<cfif isValid("integer", url.edit)>
    <cfloop query="reminders">
        <cfif reminders.id EQ url.edit>
            <cfset editing = queryGetRow(reminders, reminders.currentRow)>
            <cfbreak>
        </cfif>
    </cfloop>
</cfif>
<cfset isEditing = NOT structIsEmpty(editing)>

<!--- Values shown in the form: what was typed (after an error), the reminder being edited, or the defaults --->
<cfparam name="url.prescriptionId" default="">
<cfif isPost AND arrayLen(errors) AND listFind("create,update", form.formAction ?: "")>
    <cfset shown = {rxId: form.prescriptionId ?: "", date: form.reminderDate ?: "", time: form.reminderTime ?: ""}>
<cfelseif isEditing>
    <cfset shown = {rxId: editing.prescription_id, date: editing.reminder_date, time: editing.reminder_time}>
<cfelse>
    <cfset shown = {rxId: url.prescriptionId, date: "", time: ""}>
</cfif>

<cffunction name="formatTime" returntype="string">
    <cfargument name="hhmm" type="string" required="true">
    <cfreturn timeFormat(parseDateTime("2000-01-01 " & arguments.hhmm), "h:mm tt")>
</cffunction>

<cfoutput>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <title>Reminders</title>
</head>
<body>

    <header>
        <strong>[Company Title]</strong> - Medication Management System
        <nav>
            <a href="profile.cfm?patientUserId=#patientUserId#">My Profile</a> |
            <a href="prescriptions.cfm?patientUserId=#patientUserId#">My Prescriptions</a> |
            <a href="#baseUrl#"><strong>Reminders</strong></a> |
            <a href="##">Calendar / Telehealth</a>
        </nav>
    </header>

    <hr>

    <cfif NOT patient.recordCount>
        <h1>Reminders</h1>
        <p>No patient was found with ID #encodeForHTML(patientUserId)#.</p>
    <cfelse>

        <h1>#isEditing ? "Edit Reminder" : "Create Reminder"#</h1>
        <p>Choose one of your prescribed medications and set when you want to be reminded.</p>
        <p>Patient: #encodeForHTML(patient.first_name & " " & patient.last_name)#</p>

        <cfif len(successMessage)>
            <p><strong>#encodeForHTML(successMessage)#</strong></p>
        </cfif>

        <cfif arrayLen(errors)>
            <p><strong>Please fix the following:</strong></p>
            <ul>
                <cfloop array="#errors#" item="err">
                    <li>#encodeForHTML(err)#</li>
                </cfloop>
            </ul>
        </cfif>

        <!--- ===== Reminder form (create or edit) ===== --->
        <cfif NOT activeRx.recordCount>
            <p>You have no active prescriptions, so you can't create a reminder yet.
               <a href="prescriptions.cfm?patientUserId=#patientUserId#">View your prescriptions</a>.</p>
        <cfelse>
            <form method="post" action="#baseUrl#" id="reminderForm">
                <h2>Reminder information</h2>
                <p>* Required fields</p>

                <input type="hidden" name="formAction" value="#isEditing ? 'update' : 'create'#">
                <cfif isEditing>
                    <input type="hidden" name="reminderId" value="#editing.id#">
                </cfif>
                <input type="hidden" name="tzOffset" id="tzOffset" value="">

                <p>
                    <label for="prescriptionId">Medication *</label><br>
                    <select id="prescriptionId" name="prescriptionId" required>
                        <option value="">Select a prescribed medication</option>
                        <cfloop query="activeRx">
                            <option value="#activeRx.prescription_id#" <cfif activeRx.prescription_id EQ shown.rxId>selected</cfif>>
                                #encodeForHTML(activeRx.name & " - " & activeRx.dosage_amount & " " & activeRx.dosage_unit)#
                            </option>
                        </cfloop>
                    </select><br>
                    <small>Only active prescriptions from your doctor are listed.</small>
                </p>

                <p>
                    <label for="reminderDate">Date *</label><br>
                    <input type="date" id="reminderDate" name="reminderDate" required
                           min="#dateFormat(now(), 'yyyy-mm-dd')#"
                           value="#encodeForHTMLAttribute(shown.date)#">
                </p>

                <p>
                    <label for="reminderTime">Time *</label><br>
                    <input type="time" id="reminderTime" name="reminderTime" required
                           value="#encodeForHTMLAttribute(shown.time)#">
                </p>

                <p>
                    <button type="button" id="cancelBtn">Cancel</button>
                    <button type="submit">#isEditing ? "Update Reminder" : "Save Reminder"#</button>
                </p>
            </form>
        </cfif>

        <!--- ===== Upcoming reminders ===== --->
        <h2>Upcoming Reminders (#upcoming.recordCount#)</h2>
        <cfif NOT upcoming.recordCount>
            <p>You have no upcoming reminders.</p>
        <cfelse>
            <table border="1" cellpadding="6">
                <thead>
                    <tr>
                        <th>Medication / strength</th>
                        <th>Date</th>
                        <th>Time</th>
                        <th>Actions</th>
                    </tr>
                </thead>
                <tbody>
                    <cfloop query="upcoming">
                        <tr>
                            <td>#encodeForHTML(upcoming.name & " - " & upcoming.dosage_amount & " " & upcoming.dosage_unit)#</td>
                            <td>#dateFormat(upcoming.reminder_date, "mmm d, yyyy")#</td>
                            <td>#formatTime(upcoming.reminder_time)#</td>
                            <td>
                                <a href="#baseUrl#&edit=#upcoming.id#">Edit</a>
                                <form method="post" action="#baseUrl#" class="deleteForm" style="display:inline">
                                    <input type="hidden" name="formAction" value="delete">
                                    <input type="hidden" name="reminderId" value="#upcoming.id#">
                                    <button type="submit">Delete</button>
                                </form>
                            </td>
                        </tr>
                    </cfloop>
                </tbody>
            </table>
        </cfif>

        <!--- ===== Past reminders ===== --->
        <h2>Past Reminders (#past.recordCount#)</h2>
        <cfif NOT past.recordCount>
            <p>You have no past reminders.</p>
        <cfelse>
            <table border="1" cellpadding="6">
                <thead>
                    <tr>
                        <th>Medication / strength</th>
                        <th>Date</th>
                        <th>Time</th>
                        <th>Actions</th>
                    </tr>
                </thead>
                <tbody>
                    <cfloop query="past">
                        <tr>
                            <td>#encodeForHTML(past.name & " - " & past.dosage_amount & " " & past.dosage_unit)#</td>
                            <td>#dateFormat(past.reminder_date, "mmm d, yyyy")#</td>
                            <td>#formatTime(past.reminder_time)#</td>
                            <td>
                                <form method="post" action="#baseUrl#" class="deleteForm" style="display:inline">
                                    <input type="hidden" name="formAction" value="delete">
                                    <input type="hidden" name="reminderId" value="#past.id#">
                                    <button type="submit">Delete</button>
                                </form>
                            </td>
                        </tr>
                    </cfloop>
                </tbody>
            </table>
        </cfif>
    </cfif>

    <script>
        // Cancel clears the form (and leaves edit mode)
        document.getElementById("cancelBtn")?.addEventListener("click", function () {
            window.location.href = "#baseUrl#";
        });

        // Send the browser's UTC offset for the chosen date and time,
        // so the reminder is stored in the patient's own time zone
        document.getElementById("reminderForm")?.addEventListener("submit", function () {
            var d = document.getElementById("reminderDate").value;
            var t = document.getElementById("reminderTime").value;
            var when = (d && t) ? new Date(d + "T" + t) : new Date();
            document.getElementById("tzOffset").value = -when.getTimezoneOffset();
        });

        // Ask before deleting
        document.querySelectorAll(".deleteForm").forEach(function (f) {
            f.addEventListener("submit", function (e) {
                if (!confirm("Delete this reminder?")) e.preventDefault();
            });
        });
    </script>

</body>
</html>
</cfoutput>