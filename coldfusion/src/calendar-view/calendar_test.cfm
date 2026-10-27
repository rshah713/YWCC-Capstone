<!---
  Read-only checks for the calendar page:
  1. the datasource connects, 2. every table/column the calendar reads exists,
  3. for a chosen user and date range, the calendar's joined queries return the same
     number of rows as plain counts on the base tables (so nothing is dropped or duplicated).
--->
<cfset dsn = "medical_management_app">
<cfset results = []>

<cffunction name="check" returntype="void">
    <cfargument name="name" required="true">
    <cfargument name="passed" required="true">
    <cfargument name="detail" default="">
    <cfargument name="columns" default="">
    <cfset arrayAppend(results, {name: arguments.name, passed: arguments.passed, detail: arguments.detail, columns: arguments.columns})>
</cffunction>

<!--- 1. Connection --->
<cftry>
    <cfquery name="qPing" datasource="#dsn#">SELECT DB_NAME() AS db</cfquery>
    <cfset check("Datasource connects", true, "Connected to " & qPing.db)>
    <cfcatch>
        <!--- cfcatch.message is generic ("Error Executing Database Query"); the real reason is in detail or the root cause --->
        <cfset reason = len(cfcatch.detail) ? cfcatch.detail : (structKeyExists(cfcatch, "rootCause") AND structKeyExists(cfcatch.rootCause, "message") ? cfcatch.rootCause.message : "")>
        <cfset check("Datasource connects", false, (len(reason) AND reason NEQ cfcatch.message) ? cfcatch.message & " " & reason : cfcatch.message)>
    </cfcatch>
</cftry>

<!--- 2. Tables and columns used by calendar.cfm --->
<cfset needed = {
    "user": "user_id,first_name,last_name",
    "doctor": "user_id",
    "patient": "user_id",
    "appointment": "appointment_id,jitsi_room_name,start_dtz,end_dtz,meeting_title,doctor_user_id,patient_user_id,has_patient_recording_consent",
    "meeting_notes": "appointment_id,meeting_summary",
    "prescription": "prescription_id,name,instructions,dosage_amount,dosage_unit",
    "medication_reminder": "id,patient_user_id,reminder_dtz,prescription_id"
}>
<cfif results[1].passed>
    <cfloop collection="#needed#" item="tbl">
        <cfquery name="qCols" datasource="#dsn#">
            SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_SCHEMA = 'dbo'
              AND TABLE_NAME = <cfqueryparam value="#tbl#" cfsqltype="cf_sql_varchar">
        </cfquery>
        <cfset found = valueList(qCols.COLUMN_NAME)>
        <cfset missing = []>
        <cfloop list="#needed[tbl]#" item="col">
            <cfif NOT listFindNoCase(found, col)><cfset arrayAppend(missing, col)></cfif>
        </cfloop>
        <cfset checkedCols = replace(needed[tbl], ",", ", ", "all")>
        <cfif qCols.recordCount EQ 0>
            <cfset check("Table dbo.#tbl# exists", false, "Table not found", checkedCols)>
        <cfelse>
            <cfset check("Table dbo.#tbl# has calendar columns", arrayIsEmpty(missing),
                arrayIsEmpty(missing) ? "All #listLen(needed[tbl])# columns present" : "Missing: " & arrayToList(missing, ", "),
                checkedCols)>
        </cfif>
    </cfloop>
</cfif>

<!--- 3. Accuracy checks for one user (optional) --->
<cfparam name="url.user_id" default="">
<cfparam name="url.from_date" default="#dateFormat(createDate(year(now()), month(now()), 1), 'yyyy-mm-dd')#">
<cfparam name="url.to_date" default="#dateFormat(dateAdd('d', -1, dateAdd('m', 1, createDate(year(now()), month(now()), 1))), 'yyyy-mm-dd')#">
<cfset allPassed = arrayLen(results) AND NOT arrayLen(arrayFilter(results, function(r) { return NOT r.passed; }))>

<cfif allPassed AND isValid("integer", url.user_id) AND isDate(url.from_date) AND isDate(url.to_date)>
    <cfset rangeStart = parseDateTime(url.from_date)>
    <cfset rangeEnd = dateAdd("d", 1, parseDateTime(url.to_date))>

    <cfloop list="doctor_user_id,patient_user_id" item="col">
        <cfquery name="qPlain" datasource="#dsn#">
            SELECT COUNT(*) AS n FROM dbo.appointment
            WHERE #col# = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
              AND start_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
              AND start_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
        </cfquery>
        <cfquery name="qJoined" datasource="#dsn#">
            SELECT COUNT(*) AS n FROM dbo.appointment a
            INNER JOIN dbo.[user] other ON other.user_id = a.<cfif col EQ "doctor_user_id">patient_user_id<cfelse>doctor_user_id</cfif>
            LEFT JOIN dbo.meeting_notes mn ON mn.appointment_id = a.appointment_id
            WHERE a.#col# = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
              AND a.start_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
              AND a.start_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
        </cfquery>
        <cfset check("Appointments as #listFirst(col, '_')#: calendar rows match table rows",
            qPlain.n EQ qJoined.n, "Table: #qPlain.n#, calendar query: #qJoined.n#")>
    </cfloop>

    <cfquery name="qPlainR" datasource="#dsn#">
        SELECT COUNT(*) AS n FROM dbo.medication_reminder
        WHERE patient_user_id = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
          AND reminder_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
          AND reminder_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
    </cfquery>
    <cfquery name="qJoinedR" datasource="#dsn#">
        SELECT COUNT(*) AS n FROM dbo.medication_reminder mr
        INNER JOIN dbo.prescription pr ON pr.prescription_id = mr.prescription_id
        WHERE mr.patient_user_id = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
          AND mr.reminder_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
          AND mr.reminder_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
    </cfquery>
    <cfset check("Medication reminders: calendar rows match table rows",
        qPlainR.n EQ qJoinedR.n, "Table: #qPlainR.n#, calendar query: #qJoinedR.n#")>
</cfif>

<!doctype html>
<html>
<head><meta charset="utf-8"><title>Calendar database checks</title></head>
<body>
<h1>Calendar database checks</h1>

<form method="get" action="calendar_test.cfm">
    <label>User ID (optional) <input type="text" name="user_id" value="<cfoutput>#encodeForHTMLAttribute(url.user_id)#</cfoutput>"></label>
    <label>From <input type="date" name="from_date" value="<cfoutput>#encodeForHTMLAttribute(url.from_date)#</cfoutput>"></label>
    <label>To <input type="date" name="to_date" value="<cfoutput>#encodeForHTMLAttribute(url.to_date)#</cfoutput>"></label>
    <button type="submit">Run checks</button>
</form>

<table border="1" cellpadding="4">
    <tr><th>Result</th><th>Check</th><th>Columns checked</th><th>Detail</th></tr>
    <cfoutput>
    <cfloop array="#results#" item="r">
        <tr>
            <td>#r.passed ? "PASS" : "FAIL"#</td>
            <td>#encodeForHTML(r.name)#</td>
            <td>#encodeForHTML(r.columns)#</td>
            <td>#encodeForHTML(r.detail)#</td>
        </tr>
    </cfloop>
    </cfoutput>
</table>

<p><a href="calendar.cfm">Back to calendar</a></p>
</body>
</html>
