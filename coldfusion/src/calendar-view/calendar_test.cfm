<!---
  Read-only checks for the calendar. Nothing in the database is changed.
  1. The database connects.
  2. Every table and column CalendarData.cfc uses exists.
  3. For one user and date range, the calendar returns the same number of rows as the tables.
  4. The JSON test file version returns the same columns as the database version.
--->
<cfset db = new CalendarData()>
<cfset dsn = db.getDatasource()>
<cfset results = []>

<!--- Adds one row to the results table --->
<cffunction name="check" returntype="void">
    <cfargument name="name" required="true">
    <cfargument name="passed" required="true">
    <cfargument name="detail" default="">
    <cfargument name="columns" default="">
    <cfset arrayAppend(results, {name: arguments.name, passed: arguments.passed, detail: arguments.detail, columns: arguments.columns})>
</cffunction>

<!--- 1. Connection: ask the database for its name --->
<cftry>
    <cfquery name="qPing" datasource="#dsn#">SELECT DB_NAME() AS db</cfquery>
    <cfset check("Datasource connects", true, "Connected to " & qPing.db)>
    <cfcatch>
        <!--- cfcatch.message is generic ("Error Executing Database Query"); the real reason is in detail or the root cause --->
        <cfset reason = len(cfcatch.detail) ? cfcatch.detail : (structKeyExists(cfcatch, "rootCause") AND structKeyExists(cfcatch.rootCause, "message") ? cfcatch.rootCause.message : "")>
        <cfset check("Datasource connects", false, (len(reason) AND reason NEQ cfcatch.message) ? cfcatch.message & " " & reason : cfcatch.message)>
    </cfcatch>
</cftry>
<cfset connected = results[1].passed>

<!--- 2. Tables and columns: compare CalendarData's list with what the database really has --->
<cfif connected>
    <cfset needed = db.requiredColumns()>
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

<!--- 3. Row counts for one user (only when a User ID is typed in) --->
<cfparam name="url.user_id" default="">
<cfparam name="url.from_date" default="#dateFormat(createDate(year(now()), month(now()), 1), 'yyyy-mm-dd')#">
<cfparam name="url.to_date" default="#dateFormat(dateAdd('d', -1, dateAdd('m', 1, createDate(year(now()), month(now()), 1))), 'yyyy-mm-dd')#">
<cfset allPassed = NOT arrayLen(arrayFilter(results, function(r) { return NOT r.passed; }))>

<cfif allPassed AND isValid("integer", url.user_id) AND isDate(url.from_date) AND isDate(url.to_date)>
    <cfset rangeStart = parseDateTime(url.from_date)>
    <cfset rangeEnd = dateAdd("d", 1, parseDateTime(url.to_date))>

    <!--- Plain count straight from the table vs. what the calendar returns, for each role --->
    <cfloop list="doctor,patient" item="role">
        <cfquery name="qPlain" datasource="#dsn#">
            SELECT COUNT(*) AS n FROM dbo.appointment
            WHERE #role#_user_id = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
              AND start_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
              AND start_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
        </cfquery>
        <cfset calendarRows = db.getAppointments(role, url.user_id, rangeStart, rangeEnd).recordCount>
        <cfset check("Appointments as #role#: calendar rows match table rows",
            qPlain.n EQ calendarRows, "Table: #qPlain.n#, calendar: #calendarRows#")>
    </cfloop>

    <cfquery name="qPlainR" datasource="#dsn#">
        SELECT COUNT(*) AS n FROM dbo.medication_reminder
        WHERE patient_user_id = <cfqueryparam value="#url.user_id#" cfsqltype="cf_sql_bigint">
          AND reminder_dtz >= <cfqueryparam value="#rangeStart#" cfsqltype="cf_sql_timestamp">
          AND reminder_dtz <  <cfqueryparam value="#rangeEnd#" cfsqltype="cf_sql_timestamp">
    </cfquery>
    <cfset calendarRows = db.getReminders(url.user_id, rangeStart, rangeEnd).recordCount>
    <cfset check("Medication reminders: calendar rows match table rows",
        qPlainR.n EQ calendarRows, "Table: #qPlainR.n#, calendar: #calendarRows#")>
</cfif>

<!--- 4. Test file vs. database: both versions must return the same columns (works even with no data) --->
<cfset testData = new CalendarTestData()>
<cfif connected AND testData.isAvailable()>
    <cfset today = createDate(year(now()), month(now()), day(now()))>
    <cfset tomorrow = dateAdd("d", 1, today)>
    <cfset pairs = [
        {name: "person", fromDb: db.getPerson("patient", 0), fromFile: testData.getPerson("patient", 0)},
        {name: "appointments", fromDb: db.getAppointments("patient", 0, today, tomorrow), fromFile: testData.getAppointments("patient", 0, today, tomorrow)},
        {name: "reminders", fromDb: db.getReminders(0, today, tomorrow), fromFile: testData.getReminders(0, today, tomorrow)}
    ]>
    <cfloop array="#pairs#" item="p">
        <cfset dbCols = listSort(lCase(p.fromDb.columnList), "text")>
        <cfset fileCols = listSort(lCase(p.fromFile.columnList), "text")>
        <cfset check("Test file matches database: #p.name#", dbCols EQ fileCols,
            dbCols EQ fileCols ? "Same columns" : "Database: #dbCols# / Test file: #fileCols#",
            replace(dbCols, ",", ", ", "all"))>
    </cfloop>
</cfif>

<!doctype html>
<html>
<head><meta charset="utf-8"><title>Calendar database checks</title></head>
<body>
<h1>Calendar database checks</h1>

<!--- Optional user and dates for check 3 --->
<form method="get" action="calendar_test.cfm">
    <label>User ID (optional) <input type="text" name="user_id" value="<cfoutput>#encodeForHTMLAttribute(url.user_id)#</cfoutput>"></label>
    <label>From <input type="date" name="from_date" value="<cfoutput>#encodeForHTMLAttribute(url.from_date)#</cfoutput>"></label>
    <label>To <input type="date" name="to_date" value="<cfoutput>#encodeForHTMLAttribute(url.to_date)#</cfoutput>"></label>
    <button type="submit">Run checks</button>
</form>

<!--- One row per check --->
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
