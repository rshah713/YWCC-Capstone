<!--- Auth: redirect unsigned-in visitors to sign-in --->
<cfinclude template="../templates/auth_wall.cfm">

<!--- Doctor-only: patients and any other role go to the post-login page --->
<cfscript>
    if (session.role NEQ "doctor") {
        location(url="/" & application.authSuccessRedirect, addToken=false);
    }
</cfscript>

<cfset searchBy = "id">
<cfset searchTerm = "">
<cfset isSearch = false>

<cfif structKeyExists(url, "search_by") AND url.search_by EQ "name">
    <cfset searchBy = "name">
</cfif>
<cfif structKeyExists(url, "q") AND len(trim(url.q))>
    <cfset isSearch = true>
    <cfset searchTerm = trim(url.q)>
</cfif>

<!--- A non-numeric patient id cannot match a user_id --->
<cfset runQuery = true>
<cfif isSearch AND searchBy EQ "id" AND NOT isValid("integer", searchTerm)>
    <cfset runQuery = false>
</cfif>

<cfif runQuery>
    <cfquery name="patients" datasource="medical_management_app">
        SELECT
            <cfif NOT isSearch>TOP (10)</cfif>
            u.user_id,
            u.first_name,
            u.last_name,
            u.date_of_birth,
            u.gender
        FROM dbo.patient p
        INNER JOIN dbo.[user] u ON u.user_id = p.user_id
        <cfif isSearch>
            WHERE
            <cfif searchBy EQ "id">
                u.user_id = <cfqueryparam value="#searchTerm#" cfsqltype="cf_sql_bigint">
            <cfelse>
                LOWER(u.first_name) LIKE <cfqueryparam value="%#lCase(searchTerm)#%" cfsqltype="cf_sql_varchar">
                OR LOWER(u.last_name) LIKE <cfqueryparam value="%#lCase(searchTerm)#%" cfsqltype="cf_sql_varchar">
                OR LOWER(u.first_name + ' ' + u.last_name) LIKE <cfqueryparam value="%#lCase(searchTerm)#%" cfsqltype="cf_sql_varchar">
            </cfif>
        </cfif>
        ORDER BY u.user_id
    </cfquery>
</cfif>

<!DOCTYPE html>
<html>
<head>
    <cfinclude template="../templates/sharedHTMLHead.cfm">
    <title>Patient Search</title>
</head>
<body>

<cfinclude template="../templates/navbar.cfm">

<cfoutput>
<div class="page-content page">
    <h1>Patient search</h1>

    <form class="search-row" method="get">
        <select name="search_by">
            <option value="id" <cfif searchBy EQ "id">selected</cfif>>Patient ID</option>
            <option value="name" <cfif searchBy EQ "name">selected</cfif>>Name</option>
        </select>
        <input type="text" name="q" value="#encodeForHTMLAttribute(searchTerm)#" aria-label="Search">
        <button type="submit">Search</button>
    </form>

    <cfif NOT runQuery OR NOT patients.recordCount>
        <p>No patients found.</p>
    <cfelse>
        <div class="table-scroll">
        <table border="1" cellpadding="6">
            <thead>
                <tr>
                    <th>Patient Name</th>
                    <th>Patient ID</th>
                    <th>DOB</th>
                    <th>Gender</th>
                    <th>Action</th>
                </tr>
            </thead>
            <tbody>
                <cfloop query="patients">
                    <tr>
                        <td>#encodeForHTML(patients.last_name & ", " & patients.first_name)#</td>
                        <td>#encodeForHTML(patients.user_id)#</td>
                        <td>#encodeForHTML(dateFormat(patients.date_of_birth, "yyyy-mm-dd"))#</td>
                        <td>#encodeForHTML(patients.gender)#</td>
                        <td>
                            <form method="get" action="/doctor/prescription-entry.cfm" style="display: inline;">
                                <input type="hidden" name="patient_user_id" value="#encodeForHTMLAttribute(patients.user_id)#">
                                <button type="submit">Prescriptions</button>
                            </form>
                            <form method="get" action="/doctor/schedule.cfm" style="display: inline;">
                                <input type="hidden" name="patient_user_id" value="#encodeForHTMLAttribute(patients.user_id)#">
                                <button type="submit">Schedule</button>
                            </form>
                        </td>
                    </tr>
                </cfloop>
            </tbody>
        </table>
        </div>
    </cfif>
</div>
</cfoutput>

</body>
</html>
