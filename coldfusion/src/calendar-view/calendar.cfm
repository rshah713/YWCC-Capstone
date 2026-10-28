<!---
  Calendar page (read-only, unstyled).
  Doctors see their appointments; patients see their appointments and medication reminders.
  The data comes from CalendarData.cfc (database) or CalendarTestData.cfc (JSON test file).
  The user id is typed in for now; once login exists it should come from the session instead.
--->

<!--- Form values, with this month as the default date range --->
<cfparam name="url.source" default="db">
<cfparam name="url.role" default="patient">
<cfparam name="url.user_id" default="">
<cfparam name="url.from_date" default="#dateFormat(createDate(year(now()), month(now()), 1), 'yyyy-mm-dd')#">
<cfparam name="url.to_date" default="#dateFormat(dateAdd('d', -1, dateAdd('m', 1, createDate(year(now()), month(now()), 1))), 'yyyy-mm-dd')#">

<!--- Check the form values before loading anything --->
<cfset errors = []>
<cfset loaded = structKeyExists(url, "load")>
<cfif loaded>
    <cfif url.source EQ "db">
        <cfset data = new CalendarData()>
    <cfelseif url.source EQ "file">
        <cfset data = new CalendarTestData()>
        <cfif NOT data.isAvailable()>
            <cfset arrayAppend(errors, "Test data file not found: coldfusion/test-data/calendar-view/calendar-test-data.json")>
        </cfif>
    <cfelse>
        <cfset arrayAppend(errors, "Data source must be db or file.")>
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

<!--- Load the calendar. The range ends at the start of the day after "To", so the whole To day is included. --->
<cfif loaded AND arrayIsEmpty(errors)>
    <cfset rangeStart = parseDateTime(url.from_date)>
    <cfset rangeEnd = dateAdd("d", 1, parseDateTime(url.to_date))>
    <cfset qPerson = data.getPerson(url.role, url.user_id)>
    <cfset qAppointments = data.getAppointments(url.role, url.user_id, rangeStart, rangeEnd)>
    <cfif url.role EQ "patient">
        <cfset qReminders = data.getReminders(url.user_id, rangeStart, rangeEnd)>
    </cfif>
</cfif>

<!doctype html>
<html>
<head>
    <meta charset="utf-8">
    <title>Calendar</title>
</head>
<body>
<h1>Calendar</h1>

<!--- Pick whose calendar to show and which dates --->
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

<!--- Show any problems with the form values --->
<cfif NOT arrayIsEmpty(errors)>
    <ul>
        <cfloop array="#errors#" item="e"><li><cfoutput>#encodeForHTML(e)#</cfoutput></li></cfloop>
    </ul>
</cfif>

<!--- The calendar: who it belongs to, their appointments, and (for patients) their reminders --->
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
