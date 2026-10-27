<!---
  Calendar component (read-only, unstyled).
  Doctors see their appointments; patients see their appointments and medication reminders.
  Table and column names follow the team's database diagram.
  The user id is typed in for now; once login exists it should come from the session instead.
  "Test file" mode reads fictional data from coldfusion/test-data/calendar-view/calendar-test-data.json
  instead of the database, so the page can be tried without a database connection.
--->
<cfset dsn = "medical_management_app">
<cfset testDataFile = getDirectoryFromPath(getCurrentTemplatePath()) & "../../test-data/calendar-view/calendar-test-data.json">

<cfparam name="url.source" default="db">
<cfparam name="url.role" default="patient">
<cfparam name="url.user_id" default="">
<cfparam name="url.from_date" default="#dateFormat(createDate(year(now()), month(now()), 1), 'yyyy-mm-dd')#">
<cfparam name="url.to_date" default="#dateFormat(dateAdd('d', -1, dateAdd('m', 1, createDate(year(now()), month(now()), 1))), 'yyyy-mm-dd')#">

<cfset errors = []>
<cfset loaded = structKeyExists(url, "load")>
<cfif loaded>
    <cfif NOT listFindNoCase("db,file", url.source)>
        <cfset arrayAppend(errors, "Data source must be db or file.")>
    <cfelseif url.source EQ "file" AND NOT fileExists(testDataFile)>
        <cfset arrayAppend(errors, "Test data file not found: coldfusion/test-data/calendar-view/calendar-test-data.json")>
    </cfif>
    <cfif NOT listFindNoCase("doctor,patient", url.role)>
        <cfset arrayAppend(errors, "Role must be doctor or patient.")>
    </cfif>
    <cfif NOT isValid("integer", url.user_id)>
        <cfset arrayAppend(errors, "User ID must be a whole number.")>
    </cfif>
    <cfif NOT isDate(url.from_date) OR NOT isDate(url.to_date)>
        <cfset arrayAppend(errors, "From and To must be valid dates (yyyy-mm-dd).")>
    </cfif>
</cfif>

<cfif loaded AND arrayIsEmpty(errors)>
    <!--- Range is inclusive of the whole To day --->
    <cfset rangeStart = parseDateTime(url.from_date)>
    <cfset rangeEnd = dateAdd("d", 1, parseDateTime(url.to_date))>
</cfif>

<cfif loaded AND arrayIsEmpty(errors) AND url.source EQ "db">
    <!--- The signed-in person (doctor or patient) --->
    <cfquery name="qPerson" datasource="#dsn#">
        SELECT u.user_id, u.first_name, u.last_name
        FROM dbo.[user] u
        <cfif url.role EQ "doctor">
            INNER JOIN dbo.doctor d ON d.user_id = u.user_id
        <cfelse>
            INNER JOIN dbo.patient p ON p.user_id = u.user_id
        </cfif>
        WHERE u.user_id = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
    </cfquery>

    <!--- Appointments: the other person's name comes from the user table --->
    <cfquery name="qAppointments" datasource="#dsn#">
        SELECT a.appointment_id,
               a.meeting_title,
               a.start_dtz,
               a.end_dtz,
               a.jitsi_room_name,
               a.has_patient_recording_consent,
               other.first_name AS other_first_name,
               other.last_name  AS other_last_name,
               mn.meeting_summary
        FROM dbo.appointment a
        <cfif url.role EQ "doctor">
            INNER JOIN dbo.[user] other ON other.user_id = a.patient_user_id
        <cfelse>
            INNER JOIN dbo.[user] other ON other.user_id = a.doctor_user_id
        </cfif>
        LEFT JOIN dbo.meeting_notes mn ON mn.appointment_id = a.appointment_id
        WHERE <cfif url.role EQ "doctor">a.doctor_user_id<cfelse>a.patient_user_id</cfif>
                = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
          AND a.start_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
          AND a.start_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
        ORDER BY a.start_dtz
    </cfquery>

    <!--- Medication reminders (patients only), with the prescription they belong to --->
    <cfif url.role EQ "patient">
        <cfquery name="qReminders" datasource="#dsn#">
            SELECT mr.id AS reminder_id,
                   mr.reminder_dtz,
                   pr.prescription_id,
                   pr.name,
                   pr.dosage_amount,
                   pr.dosage_unit,
                   pr.instructions
            FROM dbo.medication_reminder mr
            INNER JOIN dbo.prescription pr ON pr.prescription_id = mr.prescription_id
            WHERE mr.patient_user_id = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
              AND mr.reminder_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
              AND mr.reminder_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
            ORDER BY mr.reminder_dtz
        </cfquery>
    </cfif>
</cfif>

<!--- Test file mode: build the same three result sets from the JSON file --->
<cfif loaded AND arrayIsEmpty(errors) AND url.source EQ "file">
<cfscript>
    data = deserializeJSON(fileRead(testDataFile));
    uid = val(url.user_id);

    function findBy(rows, key, value) {
        for (var row in rows) {
            if (row[key] == value) return row;
        }
        return {};
    }

    // The signed-in person: must be in "user" and in "doctor" or "patient"
    qPerson = queryNew("user_id,first_name,last_name", "bigint,varchar,varchar");
    person = findBy(data.user, "user_id", uid);
    if (!structIsEmpty(person) && !structIsEmpty(findBy(data[url.role], "user_id", uid))) {
        queryAddRow(qPerson, {user_id: person.user_id, first_name: person.first_name, last_name: person.last_name});
    }

    // Appointments in range, with the other person's name and any meeting summary
    myCol = url.role == "doctor" ? "doctor_user_id" : "patient_user_id";
    otherCol = url.role == "doctor" ? "patient_user_id" : "doctor_user_id";
    matches = [];
    for (a in data.appointment) {
        startAt = parseDateTime(a.start_dtz);
        if (a[myCol] == uid && startAt >= rangeStart && startAt < rangeEnd) {
            arrayAppend(matches, a);
        }
    }
    arraySort(matches, function(x, y) { return dateCompare(parseDateTime(x.start_dtz), parseDateTime(y.start_dtz)); });
    qAppointments = queryNew(
        "appointment_id,meeting_title,start_dtz,end_dtz,jitsi_room_name,has_patient_recording_consent,other_first_name,other_last_name,meeting_summary",
        "bigint,varchar,timestamp,timestamp,varchar,bit,varchar,varchar,varchar");
    for (a in matches) {
        other = findBy(data.user, "user_id", a[otherCol]);
        notes = findBy(data.meeting_notes, "appointment_id", a.appointment_id);
        queryAddRow(qAppointments, {
            appointment_id: a.appointment_id,
            meeting_title: a.meeting_title,
            start_dtz: parseDateTime(a.start_dtz),
            end_dtz: parseDateTime(a.end_dtz),
            jitsi_room_name: a.jitsi_room_name,
            has_patient_recording_consent: a.has_patient_recording_consent,
            other_first_name: structKeyExists(other, "first_name") ? other.first_name : "",
            other_last_name: structKeyExists(other, "last_name") ? other.last_name : "",
            meeting_summary: structKeyExists(notes, "meeting_summary") ? notes.meeting_summary : ""
        });
    }

    // Medication reminders in range (patients only), with their prescription
    if (url.role == "patient") {
        matches = [];
        for (r in data.medication_reminder) {
            remindAt = parseDateTime(r.reminder_dtz);
            if (r.patient_user_id == uid && remindAt >= rangeStart && remindAt < rangeEnd) {
                arrayAppend(matches, r);
            }
        }
        arraySort(matches, function(x, y) { return dateCompare(parseDateTime(x.reminder_dtz), parseDateTime(y.reminder_dtz)); });
        qReminders = queryNew(
            "reminder_id,reminder_dtz,prescription_id,name,dosage_amount,dosage_unit,instructions",
            "bigint,timestamp,bigint,varchar,bigint,varchar,varchar");
        for (r in matches) {
            rx = findBy(data.prescription, "prescription_id", r.prescription_id);
            if (structIsEmpty(rx)) continue;  // same as the database INNER JOIN
            queryAddRow(qReminders, {
                reminder_id: r.id,
                reminder_dtz: parseDateTime(r.reminder_dtz),
                prescription_id: rx.prescription_id,
                name: rx.name,
                dosage_amount: rx.dosage_amount,
                dosage_unit: rx.dosage_unit,
                instructions: rx.instructions
            });
        }
    }
</cfscript>
</cfif>

<!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <title>Calendar</title>
</head>
<body>
<h1>Calendar</h1>

<form method="get" action="calendar.cfm">
    <label>Data from
        <select name="source">
            <option value="db" <cfif url.source EQ "db">selected</cfif>>Database</option>
            <option value="file" <cfif url.source EQ "file">selected</cfif>>Test file</option>
        </select>
    </label>
    <label>Role
        <select name="role">
            <option value="patient" <cfif url.role EQ "patient">selected</cfif>>Patient</option>
            <option value="doctor" <cfif url.role EQ "doctor">selected</cfif>>Doctor</option>
        </select>
    </label>
    <label>User ID <input type="text" name="user_id" value="<cfoutput>#encodeForHTMLAttribute(url.user_id)#</cfoutput>"></label>
    <label>From <input type="date" name="from_date" value="<cfoutput>#encodeForHTMLAttribute(url.from_date)#</cfoutput>"></label>
    <label>To <input type="date" name="to_date" value="<cfoutput>#encodeForHTMLAttribute(url.to_date)#</cfoutput>"></label>
    <button type="submit" name="load" value="1">Load calendar</button>
</form>

<cfif NOT arrayIsEmpty(errors)>
    <ul>
        <cfloop array="#errors#" item="e"><li><cfoutput>#encodeForHTML(e)#</cfoutput></li></cfloop>
    </ul>
</cfif>

<cfif loaded AND arrayIsEmpty(errors)>
<cfoutput>
    <cfif qPerson.recordCount EQ 0>
        <p>No #encodeForHTML(url.role)# found with user ID #encodeForHTML(url.user_id)#.</p>
    <cfelse>
        <h2>#encodeForHTML(qPerson.first_name & " " & qPerson.last_name)# (#encodeForHTML(url.role)#)</h2>
        <p>Showing #encodeForHTML(url.from_date)# to #encodeForHTML(url.to_date)#<cfif url.source EQ "file"> (from the test data file, not the database)</cfif></p>

        <h3>Appointments (#qAppointments.recordCount#)</h3>
        <cfif qAppointments.recordCount EQ 0>
            <p>No appointments in this range.</p>
        <cfelse>
            <table border="1" cellpadding="4">
                <tr>
                    <th>ID</th><th>Title</th><th>Date</th><th>Start</th><th>End</th>
                    <th><cfif url.role EQ "doctor">Patient<cfelse>Doctor</cfif></th>
                    <th>Meeting room</th><th>Recording consent</th><th>Meeting summary</th>
                </tr>
                <cfloop query="qAppointments">
                <tr>
                    <td>#qAppointments.appointment_id#</td>
                    <td>#encodeForHTML(qAppointments.meeting_title)#</td>
                    <td>#dateFormat(qAppointments.start_dtz, "ddd, mmm d, yyyy")#</td>
                    <td>#timeFormat(qAppointments.start_dtz, "h:mm tt")#</td>
                    <td>#timeFormat(qAppointments.end_dtz, "h:mm tt")#</td>
                    <td><cfif url.role EQ "patient">Dr. </cfif>#encodeForHTML(qAppointments.other_first_name & " " & qAppointments.other_last_name)#</td>
                    <td>#encodeForHTML(qAppointments.jitsi_room_name)#</td>
                    <td>#yesNoFormat(val(qAppointments.has_patient_recording_consent))#</td>
                    <td><cfif len(qAppointments.meeting_summary)>#encodeForHTML(qAppointments.meeting_summary)#<cfelse>(not available yet)</cfif></td>
                </tr>
                </cfloop>
            </table>
        </cfif>

        <cfif url.role EQ "patient">
            <h3>Medication reminders (#qReminders.recordCount#)</h3>
            <cfif qReminders.recordCount EQ 0>
                <p>No medication reminders in this range.</p>
            <cfelse>
                <table border="1" cellpadding="4">
                    <tr><th>ID</th><th>Date</th><th>Time</th><th>Medication</th><th>Dosage</th><th>Prescription ID</th><th>Instructions</th></tr>
                    <cfloop query="qReminders">
                    <tr>
                        <td>#qReminders.reminder_id#</td>
                        <td>#dateFormat(qReminders.reminder_dtz, "ddd, mmm d, yyyy")#</td>
                        <td>#timeFormat(qReminders.reminder_dtz, "h:mm tt")#</td>
                        <td>#encodeForHTML(qReminders.name)#</td>
                        <td>#encodeForHTML(qReminders.dosage_amount & " " & qReminders.dosage_unit)#</td>
                        <td>#qReminders.prescription_id#</td>
                        <td>#encodeForHTML(qReminders.instructions)#</td>
                    </tr>
                    </cfloop>
                </table>
            </cfif>
        </cfif>
    </cfif>
</cfoutput>
</cfif>

<p><a href="calendar_test.cfm">Run database checks</a></p>
</body>
</html>
